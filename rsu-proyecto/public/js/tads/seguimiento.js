/**
 * Módulo de Seguimiento en vivo (Tads)
 *
 * Muestra en un mapa (Leaflet + OpenStreetMap) los recorridos que registra la app del conductor.
 * Cada pocos segundos pide una sola vez los datos de todos los recorridos del día y solo las ubicaciones nuevas:
 * el navegador recuerda el último punto de cada recorrido. Se detiene si la pestaña está oculta.
 */
(function (global) {
    'use strict';

    const Tads = (global.Tads = global.Tads || {});
    Tads.Modulos = Tads.Modulos || {};

    const CENTRO = [-6.7686, -79.8395];   // José Leonardo Ortiz, Chiclayo
    const COLORES = { en_ruta: '#059669', sin_senal: '#d97706', sin_cerrar: '#dc2626', completado: '#475569' };
    const INSIGNIAS = { en_ruta: 'verde', sin_senal: 'ambar', sin_cerrar: 'rojo', completado: 'gris' };
    const FILTROS = {
        total: { texto: 'todos', cumple: () => true },
        en_ruta: { texto: 'en ruta', cumple: (r) => r.estado === 'en_ruta' },
        atencion: { texto: 'que requieren atención', cumple: (r) => r.estado === 'sin_senal' || r.estado === 'sin_cerrar' },
        finalizados: { texto: 'finalizados', cumple: (r) => r.estado === 'completado' },
    };

    const esc = (v) => Tads.escapar(v);

    /** 75 → «1 min 15 s»; 3900 → «1 h 5 min». */
    function tiempo(segundos) {
        const s = Math.max(0, Math.round(segundos ?? 0));
        if (s < 60) return `${s} s`;
        if (s < 3600) return `${Math.floor(s / 60)} min ${s % 60} s`;

        return `${Math.floor(s / 3600)} h ${Math.floor((s % 3600) / 60)} min`;
    }

    Tads.Modulos.seguimiento = {
        init: function (contenedor) {
            const campo = (id) => document.getElementById(id);
            const segundos = Math.max(3, Number(contenedor.dataset.segundos) || 5);

            let recorridos = [];
            let elegido = Number(contenedor.dataset.recorrido) || null;
            let filtroKpi = 'total';
            let consulta = 0;           // cada cambio de filtro invalida las respuestas anteriores
            let temporizador = null;
            let encuadrar = true;       // centrar el mapa en la siguiente respuesta
            let fallos = 0;
            const trazos = new Map();   // recorrido => { ultimo, puntos: [[id, lat, lng, momento]] }
            const zonas = new Map();    // zona => vértices
            const capas = new Map();    // recorrido => { grupo, marcador }
            const opiniones = new Map();

            const mapa = L.map(campo('mapaSeguimiento')).setView(CENTRO, 14);
            L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
                maxZoom: 19,
                attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a> contributors',
            }).addTo(mapa);
            const capaZonas = L.layerGroup().addTo(mapa);
            let zonasDibujadas = '';

            const visibles = () => recorridos.filter(FILTROS[filtroKpi].cumple);
            const buscar = (id) => recorridos.find((r) => r.id === id);

            /* ---------------------------------------------------------- datos */

            function parametros() {
                const q = new URLSearchParams({
                    fecha: campo('filtroFecha').value, turno_id: campo('filtroTurno').value, zona_id: campo('filtroZona').value,
                });
                if (elegido) q.set('seleccionado', elegido);
                trazos.forEach((t, id) => q.set(`desde[${id}]`, t.ultimo));
                // Los perímetros se piden al empezar y cuando aparece una zona que aún no se tiene.
                if (!zonas.size || recorridos.some((r) => !zonas.has(r.zona_id))) q.set('con_zonas', '1');

                return q;
            }

            function conexion(estado, texto) {
                const aviso = campo('estadoConexion');
                aviso.className = `sg-conexion ${estado}`;
                aviso.textContent = texto;
            }

            function programar(ms) {
                clearTimeout(temporizador);
                temporizador = setTimeout(cargar, ms);
            }

            async function cargar() {
                clearTimeout(temporizador);
                const numero = ++consulta;
                const { ok, estado, json } = await Tads.peticion(`${contenedor.dataset.urlDatos}?${parametros()}`);
                if (numero !== consulta) return;   // llegó tarde: ya se pidió otra cosa

                if (!ok) {
                    if (estado === 401 || estado === 419) return conexion('caida', 'Sesión expirada');
                    if (estado === 403 || estado === 422) {
                        conexion('caida', 'No se pudo cargar');
                        return Tads.alertaDeError(estado, json, 'No se pudo cargar el seguimiento');
                    }
                    fallos += 1;
                    conexion('caida', 'Sin conexión: reintentando…');

                    return programar(Math.min(30, segundos * fallos) * 1000);
                }

                fallos = 0;
                recorridos = json.recorridos;
                Object.entries(json.zonas).forEach(([id, vertices]) => zonas.set(Number(id), vertices));
                Object.entries(json.puntos).forEach(([id, nuevos]) => agregarPuntos(Number(id), nuevos));

                if (elegido && !buscar(elegido)) elegido = null;
                // Sin ninguno elegido se toma el primero en ruta, también si arranca con la pantalla ya abierta.
                if (!elegido) {
                    elegido = recorridos.find((r) => r.estado === 'en_ruta')?.id ?? null;
                    if (elegido) {
                        encuadrar = true;
                        if (!trazos.has(elegido)) return cargar();
                    }
                }

                Object.entries(json.kpis).forEach(([clave, valor]) => {
                    const cifra = contenedor.querySelector(`[data-kpi="${clave}"] .fw-bold`);
                    if (cifra) cifra.textContent = String(valor);
                });

                pintar();

                // Un recorrido finalizado recién elegido todavía no tiene sus puntos: se piden de inmediato.
                const faltaElegido = elegido && buscar(elegido)?.total_puntos && !trazos.has(elegido);
                if (json.incompletos.length || faltaElegido) return programar(200);

                if (encuadrar) {
                    encuadrarMapa();
                    encuadrar = false;
                }

                if (json.es_hoy) {
                    conexion('viva', `En vivo · actualizado ${json.ahora}`);
                    if (!document.hidden) programar(segundos * 1000);
                } else {
                    conexion('', 'Día anterior o futuro: sin actualización automática');
                }
            }

            function agregarPuntos(id, nuevos) {
                const trazo = trazos.get(id) ?? { ultimo: 0, puntos: [] };
                let desordenado = false;

                nuevos.forEach((p) => {
                    if (p[0] <= trazo.ultimo) return;
                    const anterior = trazo.puntos[trazo.puntos.length - 1];
                    if (anterior && p[3] < anterior[3]) desordenado = true;
                    trazo.puntos.push(p);
                    trazo.ultimo = p[0];
                });
                // Si el conductor estuvo sin señal, los puntos atrasados se dibujan según la hora en que se tomaron.
                if (desordenado) trazo.puntos.sort((a, b) => a[3] - b[3] || a[0] - b[0]);

                trazos.set(id, trazo);
            }

            /* ---------------------------------------------------------- pantalla */

            function pintar() {
                pintarAviso();
                pintarLista();
                pintarMapa();
                pintarFicha();
            }

            function pintarAviso() {
                const aviso = campo('avisoFiltroKpi');
                aviso.hidden = filtroKpi === 'total';
                aviso.innerHTML = filtroKpi === 'total' ? '' : `
                    <i class="bi bi-funnel-fill"></i>
                    <span>Mostrando ${visibles().length} de ${recorridos.length} recorridos: ${FILTROS[filtroKpi].texto}.</span>
                    <button type="button" class="btn btn-link btn-sm p-0" data-quitar-filtro>Ver todos</button>`;
            }

            function pintarLista() {
                const lista = campo('listaRecorridos');
                const filas = visibles();

                if (!filas.length) {
                    lista.innerHTML = `
                        <div class="t-tarjeta"><div class="t-vacio">
                            <i class="bi bi-signpost-split"></i>
                            <h6>${recorridos.length ? 'Ningún recorrido en este filtro' : 'No hay recorridos ese día'}</h6>
                            <p>${recorridos.length ? 'Elija otra tarjeta para verlos todos.' : 'Aparecen aquí en cuanto un conductor inicia su recorrido desde la app.'}</p>
                        </div></div>`;
                    return;
                }

                const desplazamiento = lista.scrollTop;
                lista.innerHTML = filas.map((r) => `
                    <button type="button" class="sg-item ${r.id === elegido ? 'elegido' : ''}" data-recorrido="${r.id}" aria-pressed="${r.id === elegido}" style="--sg-color: ${COLORES[r.estado]}">
                        <header>
                            <strong><i class="bi bi-geo-alt-fill me-1"></i>${esc(r.zona ?? 'Sin zona')}</strong>
                            ${Tads.insignia(r.estado_texto, INSIGNIAS[r.estado])}
                        </header>
                        <small><span class="t-codigo">${esc(r.placa ?? '—')}</span> ${esc(r.conductor ?? '—')}</small>
                        <small>${esc(r.turno ?? '—')} · ${esc(r.fecha)} · inicio ${esc(r.inicio)}${r.fin ? ` · fin ${esc(r.fin)}` : ''}</small>
                        <small>${r.sin_senal === null ? `Duración ${tiempo(r.duracion)}` : `Última señal hace ${tiempo(r.sin_senal)}`}</small>
                    </button>`).join('');
                lista.scrollTop = desplazamiento;
            }

            function icono(r) {
                return L.divIcon({
                    className: '',
                    iconSize: [34, 34],
                    iconAnchor: [17, 17],
                    html: `<div class="sg-camion ${r.id === elegido ? 'elegido' : ''}" style="--sg-color: ${COLORES[r.estado]}; width: 34px; height: 34px"><i class="bi ${r.estado === 'completado' ? 'bi-flag-fill' : 'bi-truck'}"></i></div>`,
                });
            }

            /** Dónde está el vehículo: la última posición que informa el servidor (los finalizados no descargan todos sus puntos). */
            function posicion(r) {
                if (r.ultima) return [r.ultima.lat, r.ultima.lng];
                const ultimo = trazos.get(r.id)?.puntos.at(-1);

                return ultimo ? [ultimo[1], ultimo[2]] : null;
            }

            function pintarZonas() {
                const ids = [...new Set(visibles().map((r) => r.zona_id))].filter((id) => zonas.has(id));
                const firma = ids.join(',') + '|' + (buscar(elegido)?.zona_id ?? '');
                if (firma === zonasDibujadas) return;
                zonasDibujadas = firma;

                capaZonas.clearLayers();
                ids.forEach((id) => {
                    const propia = buscar(elegido)?.zona_id === id;
                    L.polygon(zonas.get(id), { color: propia ? '#059669' : '#94a3b8', weight: propia ? 2 : 1, fillOpacity: propia ? 0.08 : 0.04, interactive: false }).addTo(capaZonas);
                });
            }

            function pintarMapa() {
                pintarZonas();
                const mostrados = new Set();

                visibles().forEach((r) => {
                    const aqui = posicion(r);
                    if (!aqui) return;
                    mostrados.add(r.id);

                    let capa = capas.get(r.id);
                    if (!capa) {
                        capa = { grupo: L.layerGroup().addTo(mapa), marcador: null, firma: '' };
                        capas.set(r.id, capa);
                    }

                    // La línea solo se vuelve a dibujar si cambió algo (puntos nuevos, estado o elección).
                    const puntos = trazos.get(r.id)?.puntos ?? [];
                    const activo = r.id === elegido;
                    const firma = `${puntos.length}|${r.estado}|${activo}|${aqui}`;
                    if (firma === capa.firma) return;
                    capa.firma = firma;
                    capa.grupo.clearLayers();

                    // De un recorrido finalizado la línea completa se ve solo al elegirlo.
                    if (puntos.length > 1 && (activo || r.estado !== 'completado')) {
                        L.polyline(puntos.map((p) => [p[1], p[2]]), { color: activo ? '#2563eb' : COLORES[r.estado], weight: activo ? 5 : 4, opacity: activo ? 0.95 : 0.75 }).addTo(capa.grupo);
                        if (activo) {
                            L.circleMarker([puntos[0][1], puntos[0][2]], { radius: 7, color: '#fff', weight: 2, fillColor: '#059669', fillOpacity: 1 })
                                .bindTooltip('Inicio').addTo(capa.grupo);
                        }
                    }

                    capa.marcador = L.marker(aqui, { icon: icono(r), zIndexOffset: activo ? 1000 : 0, title: `${r.placa ?? ''} · ${r.zona ?? ''}` })
                        .on('click', () => elegir(r.id, false))
                        .addTo(capa.grupo);

                    if (activo && r.estado !== 'completado' && campo('seguirCamion').checked && !encuadrar && !mapa.getBounds().pad(-0.2).contains(aqui)) {
                        mapa.panTo(aqui);
                    }
                });

                capas.forEach((capa, id) => {
                    if (!mostrados.has(id)) {
                        capa.grupo.remove();
                        capas.delete(id);
                    }
                });
            }

            function encuadrarMapa() {
                const r = buscar(elegido);
                let puntos = [];

                if (r) {
                    puntos = (trazos.get(r.id)?.puntos ?? []).map((p) => [p[1], p[2]]).concat(zonas.get(r.zona_id) ?? []);
                    if (!puntos.length && posicion(r)) puntos = [posicion(r)];
                } else {
                    visibles().forEach((x) => { puntos = puntos.concat(zonas.get(x.zona_id) ?? []); });
                }

                if (puntos.length > 1) mapa.fitBounds(puntos, { padding: [30, 30], maxZoom: 17 });
                else mapa.setView(puntos[0] ?? CENTRO, puntos.length ? 16 : 14);
            }

            function pintarFicha() {
                const ficha = campo('fichaRecorrido');
                const r = buscar(elegido);
                ficha.hidden = !r;
                if (!r) return;

                const dato = (titulo, valor) => `<div><dt>${titulo}</dt><dd>${valor}</dd></div>`;
                const lista = opiniones.get(r.id)?.lista ?? [];

                ficha.innerHTML = `
                    <div class="d-flex justify-content-between align-items-start gap-2 flex-wrap">
                        <div>
                            <strong>${esc(r.zona ?? '')} · ${esc(r.vehiculo ?? '')}</strong>
                            <span class="t-codigo ms-1">${esc(r.placa ?? '')}</span>
                        </div>
                        ${Tads.insignia(r.estado_texto, INSIGNIAS[r.estado])}
                    </div>
                    <dl>
                        ${dato('Conductor', esc(r.conductor ?? '—'))}
                        ${dato('Ayudantes', r.ayudantes.length ? r.ayudantes.map(esc).join('<br>') : '—')}
                        ${dato('Turno', `${esc(r.turno ?? '—')} (${esc(r.horario ?? '—')})`)}
                        ${dato('Inicio y fin', `${esc(r.inicio)} – ${r.fin ? esc(r.fin) : 'en curso'}`)}
                        ${dato('Duración', tiempo(r.duracion))}
                        ${dato('Última ubicación', r.ultima ? `${esc(r.ultima.hora)}${r.sin_senal === null ? '' : ` (hace ${tiempo(r.sin_senal)})`}` : 'Aún no llega ninguna')}
                        ${dato('Ubicaciones registradas', String(r.total_puntos))}
                        ${r.estado === 'completado' ? dato('Observación', r.observacion ? esc(r.observacion) : '—') : ''}
                        ${r.calificaciones ? dato('Calificación', `<span class="sg-estrellas">★</span> ${r.promedio} (${r.calificaciones})`) : ''}
                    </dl>
                    ${lista.length ? `<ul class="sg-opiniones">${lista.map((o) => `
                        <li><span class="sg-estrellas">${'★'.repeat(o.estrellas)}${'☆'.repeat(5 - o.estrellas)}</span>
                            ${o.comentario ? esc(o.comentario) : '<span class="text-muted">Sin comentario</span>'}
                            <span class="text-muted">· ${esc(o.fecha)}</span></li>`).join('')}</ul>` : ''}`;

                if (r.calificaciones && opiniones.get(r.id)?.total !== r.calificaciones) cargarOpiniones(r.id, r.calificaciones);
            }

            async function cargarOpiniones(id, total) {
                opiniones.set(id, { total, lista: opiniones.get(id)?.lista ?? [] });
                const { ok, json } = await Tads.peticion(`${contenedor.dataset.urlDetalle}/${id}`);
                if (!ok) return opiniones.delete(id);

                opiniones.set(id, { total, lista: json.opiniones });
                if (elegido === id) pintarFicha();
            }

            /* ---------------------------------------------------------- acciones */

            function elegir(id, centrar = true) {
                elegido = id;
                pintar();
                encuadrar = centrar;
                if (centrar && trazos.has(id)) {
                    encuadrarMapa();
                    encuadrar = false;
                }
                cargar();
            }

            function reiniciar() {
                elegido = null;
                recorridos = [];
                trazos.clear();
                capas.forEach((capa) => capa.grupo.remove());
                capas.clear();
                capaZonas.clearLayers();
                zonasDibujadas = '';
                encuadrar = true;
                campo('listaRecorridos').innerHTML = '<div class="t-fichas-cargando"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</div>';
                campo('fichaRecorrido').hidden = true;
                cargar();
            }

            function elegirFiltro(clave) {
                filtroKpi = clave === filtroKpi ? 'total' : clave;
                contenedor.querySelectorAll('[data-kpi]').forEach((tarjeta) => {
                    const activa = tarjeta.dataset.kpi === filtroKpi;
                    tarjeta.classList.toggle('activo', activa);
                    tarjeta.setAttribute('aria-pressed', String(activa));
                });
                pintar();
                encuadrarMapa();
            }

            ['filtroFecha', 'filtroTurno', 'filtroZona'].forEach((id) => campo(id).addEventListener('change', reiniciar));
            campo('botonHoy').addEventListener('click', () => { campo('filtroFecha').value = contenedor.dataset.hoy; reiniciar(); });

            contenedor.addEventListener('click', (evento) => {
                const tarjeta = evento.target.closest('[data-kpi]');
                const item = evento.target.closest('.sg-item');
                if (tarjeta) return elegirFiltro(tarjeta.dataset.kpi);
                if (evento.target.closest('[data-quitar-filtro]')) return elegirFiltro(filtroKpi);
                if (item) elegir(Number(item.dataset.recorrido));
            });
            contenedor.addEventListener('keydown', (evento) => {
                const tarjeta = evento.target.closest('[data-kpi]');
                if (tarjeta && (evento.key === 'Enter' || evento.key === ' ')) {
                    evento.preventDefault();
                    elegirFiltro(tarjeta.dataset.kpi);
                }
            });

            // Con la pestaña oculta no se consulta; al volver se actualiza de inmediato.
            document.addEventListener('visibilitychange', () => {
                if (document.hidden) clearTimeout(temporizador);
                else cargar();
            });
            // El menú lateral cambia el ancho disponible: el mapa se vuelve a medir.
            new ResizeObserver(() => mapa.invalidateSize()).observe(campo('mapaSeguimiento'));

            cargar();
        },
    };
})(window);
