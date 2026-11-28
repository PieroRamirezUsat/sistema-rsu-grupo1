@extends('adminlte::page')

@section('title', 'Seguimiento en vivo')

@section('plugins.Leaflet', true)

@section('content')
    <div class="t-cabecera">
        <div>
            <h1 class="t-titulo">
                <span class="t-icono-titulo"><i class="bi bi-broadcast"></i></span>
                Seguimiento en vivo
            </h1>
            <p class="t-subtitulo">Los recorridos que registra la app del conductor. La pantalla se actualiza sola cada {{ $segundos }} segundos.</p>
        </div>
        <div class="d-flex align-items-center gap-2 flex-wrap">
            <span class="sg-conexion" id="estadoConexion" role="status" aria-live="polite"></span>
            @if (auth()->user()->tienePermiso('dashboard.view'))
                <a href="{{ route('admin.programaciones.dashboard') }}" class="btn t-boton t-boton-secundario"><i class="bi bi-speedometer2 me-1"></i> Ir al dashboard</a>
            @endif
        </div>
    </div>

    <div class="t-modulo"
         id="moduloSeguimiento"
         data-tads-modulo="seguimiento"
         data-url-datos="{{ route('admin.seguimiento.datos') }}"
         data-url-detalle="{{ url('admin/seguimiento') }}"
         data-segundos="{{ $segundos }}"
         data-hoy="{{ $hoy }}"
         data-recorrido="{{ $recorrido }}">

        {{-- Las tarjetas también son filtros, igual que en el dashboard de programación. --}}
        <div class="av-kpis" id="kpisSeguimiento">
            <div class="av-kpi-filtro activo" data-kpi="total" role="button" tabindex="0" aria-pressed="true" title="Ver todos los recorridos"><x-admin.kpi-card titulo="Recorridos del día" valor="0" icono="bi-signpost-split-fill" variante="azul" /></div>
            <div class="av-kpi-filtro" data-kpi="en_ruta" role="button" tabindex="0" aria-pressed="false" title="Ver solo los que están en ruta"><x-admin.kpi-card titulo="En ruta" valor="0" icono="bi-truck" variante="verde" /></div>
            <div class="av-kpi-filtro" data-kpi="atencion" role="button" tabindex="0" aria-pressed="false" title="Sin señal o con el turno terminado sin finalizar"><x-admin.kpi-card titulo="Requieren atención" valor="0" icono="bi-exclamation-triangle-fill" variante="ambar" /></div>
            <div class="av-kpi-filtro" data-kpi="finalizados" role="button" tabindex="0" aria-pressed="false" title="Ver solo los finalizados"><x-admin.kpi-card titulo="Finalizados" valor="0" icono="bi-check-circle-fill" variante="violeta" /></div>
        </div>

        <div class="t-tarjeta mb-3">
            <div class="t-tarjeta-cuerpo">
                <div class="t-filtros">
                    <div>
                        <label class="form-label fw-semibold small" for="filtroFecha">Fecha</label>
                        <input type="date" id="filtroFecha" class="form-control" value="{{ $fecha }}">
                    </div>
                    <div>
                        <label class="form-label fw-semibold small" for="filtroTurno">Turno</label>
                        <select id="filtroTurno" class="form-select">
                            <option value="">Todos los turnos</option>
                            @foreach ($turnos as $turno)
                                <option value="{{ $turno->id }}">{{ $turno->name }}</option>
                            @endforeach
                        </select>
                    </div>
                    <div>
                        <label class="form-label fw-semibold small" for="filtroZona">Zona</label>
                        <select id="filtroZona" class="form-select">
                            <option value="">Todas las zonas</option>
                            @foreach ($zonas as $zona)
                                <option value="{{ $zona->id }}">{{ $zona->name }}</option>
                            @endforeach
                        </select>
                    </div>
                    <div class="d-flex align-items-center gap-3 flex-wrap">
                        <button type="button" class="btn btn-outline-secondary rounded-3" id="botonHoy"><i class="bi bi-calendar-day me-1"></i> Hoy</button>
                        <div class="form-check form-switch mb-0">
                            <input class="form-check-input" type="checkbox" id="seguirCamion" checked>
                            <label class="form-check-label small" for="seguirCamion">Seguir al camión elegido</label>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        <div class="av-filtro-aviso" id="avisoFiltroKpi" hidden></div>

        <div class="sg-panel">
            <div class="sg-lista" id="listaRecorridos" aria-label="Recorridos">
                <div class="t-fichas-cargando"><span class="spinner-border spinner-border-sm me-2"></span>Cargando…</div>
            </div>
            <div class="sg-derecha">
                <div class="t-tarjeta sg-mapa-tarjeta">
                    <div id="mapaSeguimiento" class="sg-mapa" role="region" aria-label="Mapa de los recorridos"></div>
                </div>
                <div class="t-tarjeta sg-ficha" id="fichaRecorrido" hidden></div>
            </div>
        </div>
    </div>
@stop
