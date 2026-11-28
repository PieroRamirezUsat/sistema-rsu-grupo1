# Sistema de Gestión de Residuos Sólidos Urbanos (RSU)

Panel web y API de la Municipalidad Distrital de José Leonardo Ortiz, hechos con Laravel 12. Trabaja junto con las
aplicaciones móviles [RSUMobile](../RSUMobile) (conductor) y
[RSUClientMobile](../RSUClientMobile) (ciudadano).

## Instalación y despliegue

**[Guía de despliegue](../GUIA_DESPLIEGUE.md)**: instalación de la web (Docker, XAMPP o Codespaces) y de las dos
aplicaciones, credenciales de prueba y prueba completa.

Pruebas automáticas (opcional): `php artisan test`. Usan SQLite en memoria; las de imágenes necesitan la extensión `gd`.

### Assets de AdminLTE (`public/vendor`)

Los assets estáticos de AdminLTE y sus dependencias (bootstrap, fonts, overlayscrollbars) están versionados en `public/vendor`. No se regeneran automáticamente al instalar (`composer install` no ejecuta ningún `vendor:publish` de AdminLTE). Si en el equipo prefieren regenerarlos en lugar de versionarlos, ejecuta:

```bash
php artisan adminlte:install --only=assets --only=vendor_assets
```

### Avance 02: vacaciones, turnos, zonas y feriados

Nuevas pantallas en el menú lateral:

- **Gestión de personal → Vacaciones**: solicitudes con aprobar / rechazar / editar / eliminar. Solo el personal con contrato **nombrado** o **permanente** puede pedirlas, las fechas no pueden cruzarse con otras solicitudes pendientes o aprobadas, y solo las aprobadas descuentan días del cupo anual (30 por defecto, `config/proyecto.php` → `vacaciones.dias_por_anio`). El personal con vacaciones aprobadas deja de estar disponible para las programaciones (`Personal::disponibles($fecha)`).
- **Programación → Turnos**: CRUD de turnos (los nocturnos terminan al día siguiente). Dos turnos no pueden ocupar las mismas horas.
- **Programación → Zonas**: CRUD con perímetro dibujado en un mapa de **OpenStreetMap** (Leaflet + Leaflet.draw, sin costo ni clave). Incluye el visor del perímetro de cada zona y el botón **Ver mapa de zonas**. Departamentos, provincias y distritos salen de `config/ubigeo.php` (hoy Lambayeque; para agregar otro departamento se copia la misma estructura). Un perímetro necesita mínimo 3 coordenadas dentro de Perú y no puede cruzarse consigo mismo.
- **Programación → Feriados**: CRUD con tarjetas de resumen y filtros. El botón **Cargar Feriados Perú** consulta la API pública [Nager.Date](https://date.nager.at) (sin clave) y, si no hay internet, usa el calendario propio del sistema (`App\Services\CargadorFeriados`); no duplica los que ya existen.

Restricciones principales (todas se validan en el servidor y tienen pruebas en `tests/Feature/Avance02RestriccionesTest.php`):

- **Vacaciones:** datos obligatorios; solo personal activo con contrato nombrado o permanente vigente; fecha de inicio no pasada; no se cruzan con solicitudes pendientes/aprobadas de la misma persona (las rechazadas liberan las fechas); máximo el cupo anual restante; solo las pendientes se editan o eliminan (al editar se vuelven a aplicar todas las reglas); no se aprueba un periodo ya terminado ni a quien perdió el derecho; quien está de vacaciones aprobadas no puede registrar asistencia (manual ni con DNI); el personal con vacaciones no se puede eliminar (se marca inactivo).
- **Turnos:** nombre único, horas distintas, duración entre 1 y 12 horas, sin cruces con otros turnos, no se elimina si tiene asistencias.
- **Feriados:** fecha única entre 2020 y 10 años adelante, descripción mínima de 3 caracteres, filtros con rango válido; los inactivos no cuentan en las validaciones.
- **Zonas:** nombre único; mínimo 3 coordenadas dentro de Perú y del departamento elegido; sin puntos repetidos ni lados que se crucen; superficie entre 100 m² y 150 km²; no puede invadir otra zona (activa o inactiva); el distrito debe pertenecer a la provincia y esta al departamento.

Notas:

- Leaflet y Leaflet.draw están en `public/vendor/leaflet` y `public/vendor/leaflet-draw` (no hace falta instalarlos). Los mosaicos del mapa y el buscador de direcciones necesitan conexión a internet.
- Tras actualizar la rama ejecuta `php artisan migrate` (o `migrate:fresh --seed` para recargar los datos de ejemplo: 3 vacaciones, 16 feriados del año y 5 zonas en José Leonardo Ortiz).

## Avance 03: grupos de personal y programaciones

- **Grupos de personal** (Programación → Grupos de personal): plantillas con nombre, turno, zona, vehículo, días de la semana, conductor y ayudantes. Los ayudantes que caben salen de la capacidad del vehículo (capacidad − 1 conductor).
- **Programación** (Programación → Programación): una fila por día de trabajo.
  - *Nueva programación*: fecha de inicio, fecha de fin y grupo. Al elegir el grupo trae conductor, ayudantes y días, que se pueden cambiar. **Guardar solo se activa después de «Validar disponibilidad»**; cualquier cambio posterior vuelve a bloquearlo.
  - *Programación masiva*: varios grupos a la vez con un solo rango de fechas (con «Todos» y filtro de grupos). Es la forma rápida cuando hay decenas de grupos.
  - La validación revisa contrato vigente, vacaciones aprobadas, personal o vehículo ya asignado el mismo día y turno, función correcta, capacidad del vehículo y zona/vehículo activos. Los **feriados activos se omiten** (los inactivos no cuentan). Si hay errores se listan por persona con sugerencias de reemplazo.
  - Modificar y eliminar solo aplican a lo «Programado»; **Finalizar** desde el día programado; el **historial de cambios** sale de la bitácora; el listado exporta a Excel, PDF e imprime.
  - Las restricciones únicas de la base de datos impiden duplicar persona o vehículo el mismo día y turno aunque dos usuarios guarden a la vez.
  - Aprobar vacaciones de alguien programado en esas fechas se bloquea hasta reprogramarlo.
- Los datos de demostración (`php artisan db:seed` en local) incluyen «Grupo A» y «Grupo B».
- **Reglas para situaciones reales** (ajustables en `config/proyecto.php`, bloque `programacion`):
  - Una persona puede trabajar dos turnos el mismo día, incluso seguidos; lo único que se rechaza es el mismo turno dos veces o turnos cuyos horarios se cruzan.
    Doble y triple turno se permiten, pero la validación **avisa** (no bloquea) cuando alguien quedaría con más de 16 h seguidas (`proyecto.programacion.max_horas_seguidas`).
  - Los mensajes de la validación dicen quién, qué turno y qué días («Carlos Guerrero tiene vacaciones aprobadas los días 02/12/2026, 04/12/2026 y 07/12/2026.») y proponen qué hacer. Cambiar o desactivar un contrato, o aprobar vacaciones, se bloquea si deja días programados sin cobertura (se resuelve con «Reemplazar»).
  - El resultado de «Validar disponibilidad» se muestra en tarjetas cortas (quién · qué pasa · qué días · solución en una línea) y, cuando hay un reemplazo libre, con un botón «Cambiar por…» que lo aplica al formulario y vuelve a validar solo. La API entrega `problemas` y `notas` estructurados además de los textos.
  - Pruebas combinatorias (lentas, aparte de la suite normal): `php artisan test tests/Combinatorias` cruza cientos de situaciones y compara el validador contra un cálculo independiente.
  - **Reemplazar** (botón en Programación): cambia a un conductor, un ayudante o un vehículo (por ejemplo, al taller) en todas las programaciones pendientes de un rango, con las mismas validaciones y con historial.
  - Un feriado nuevo sobre días ya programados avisa; el listado marca esas filas y «Quitar las de feriados» las elimina de una vez.
  - Aprobar vacaciones de quien está programado se bloquea hasta reemplazarlo; al solicitarlas ya se avisa.
  - El listado marca a quien no registró asistencia en un día que ya empezó (informativo) y la validación avisa de personas con muchas faltas recientes o con contrato que vence pronto.
  - Dos grupos activos del mismo turno y con días en común no pueden compartir conductor, ayudante ni vehículo; el listado de grupos marca a quien hoy no podría trabajar.
  - Cambiar un grupo no modifica lo ya programado (es una plantilla): se avisa y se usa «Reemplazar».
  - Lógica del turno en curso (se mide con el inicio y el fin reales del turno, también el nocturno que cruza la medianoche): no se finaliza un turno que no terminó, no se programa ni se modifica un turno que ya terminó, no se mueve una programación a un turno que ya empezó si el personal no marcó en él, quien entra a cubrir en un turno en curso tiene que haber marcado asistencia en ESE turno, no se elimina una programación si alguien ya marcó asistencia (se finaliza) y no se cambia a quien ya registró su entrada. El dashboard de hoy incluye el turno de noche de ayer mientras siga en curso.
  - Si dos usuarios guardan lo mismo a la vez (misma persona o mismo vehículo, fecha y turno), uno guarda y el otro recibe un mensaje claro para volver a validar.
  - **Primeros pasos**: los formularios que dependen de otros datos (grupos, programaciones, contratos, vacaciones, asistencia, vehículos) avisan qué hay que registrar antes y dónde. Las cantidades se pueden escribir con coma decimal (`1,5`, `1.500,50`); las placas deben combinar letras y números y se guardan en mayúsculas.
  - **Varias personas a la vez**: si dos usuarios guardan lo mismo en el mismo instante, uno guarda y el otro recibe un mensaje claro (no un error 500); las operaciones que se cruzan en la base de datos se reintentan solas, solo una persona puede resolver una solicitud de vacaciones y las zonas se guardan de una en una para que no queden superpuestas.
  - Las vacaciones no cruzan de un año a otro (se dividen en dos solicitudes) y cambiar el horario de un turno con programaciones pendientes avisa.

## Avance 04: modificar programaciones, gestión de cambios y dashboard

Después de `git pull` ejecute `php artisan migrate` (crea `change_reasons` y `programming_changes`) y, en local, `php artisan db:seed --class=CambiosDemoSeeder` (motivos básicos, dos grupos que trabajan todos los días con programaciones desde hoy, una vacación que deja incompleta una programación y cambios individuales y masivos de ejemplo para ver el dashboard y la lista de cambios con datos).

- **Programación masiva** (Programación → Programación → «Programación masiva»): rango de fechas, filtro de grupos por turno y por texto. Los **feriados del rango se listan** y el usuario marca cuáles quiere trabajar (los demás se omiten). Cada grupo tiene **Editar** (conductor, vehículo y ayudantes solo para esa programación) y **Detalles del grupo** (su personal y su historial de cambios individuales y masivos). «Validar disponibilidad» aplica la validación individual **grupo por grupo** y marca cada tarjeta («Sin problemas · 6 días» / «2 problemas»); el grupo con problemas se abre solo y el botón «Cambiar por…» lo corrige.
- **Modificar programación**: tres paneles (turno, vehículo, personal) con el valor actual y el nuevo. **Cada cambio pide su motivo**: uno predefinido y/o un texto. Debajo, la tabla de cambios de esa programación, donde cada uno se puede **deshacer**. Al cambiar algo, la programación pasa a **Reprogramado** (sigue siendo pendiente: se puede modificar, eliminar y finalizar).
- **Dashboard** (Programación → Dashboard): para una fecha y turno, total de programaciones, **completas, incompletas y personal faltante**, con una tarjeta por zona. «Ver detalles» lista cada programación con su personal; el faltante (vacaciones, sin contrato, faltó o sin asistencia con el turno ya iniciado) se cambia por alguien **disponible**: la lista solo permite a quien no esté de vacaciones, tenga contrato, no tenga ese turno (ni uno que se cruce) y, si el turno de hoy ya empezó, haya marcado asistencia.
- **Diseño**: las pantallas del Avance 04 usan el mismo lenguaje visual que el resto del sistema (paleta RSU pizarra/esmeralda/ámbar, tarjetas `t-tarjeta`, insignias `t-insignia`, botones `t-boton`, `x-admin.kpi-card`, tarjetas de problema de la validación). El dashboard muestra cuatro indicadores, filtros y una tarjeta por programación con «Presentes / Faltantes» y «Ver detalles»; «Ver detalles» abre el *Editor de programación* (turno, vehículo y personal, cada cambio con su motivo y la tabla «Cambios registrados»). La programación masiva muestra una tarjeta por grupo con selects de conductor y ayudantes, filtro por turno, feriados a omitir y resultado por grupo. El cambio masivo pide confirmación con un resumen y cada cambio tiene su ventana de detalle. Todas las listas tienen buscador con lupa y «Mostrar N registros», y todo se adapta al móvil (las ventanas pasan a pantalla completa).
- **Gestión de cambios**:
  - *Motivos*: CRUD de motivos (nombre y descripción). Un motivo eliminado no borra el historial: los cambios conservan su nombre.
  - *Cambios*: lista con filtros (fecha inicio/fin y tipo), detalle con valores previos y nuevos (programación, usuario, fecha, motivo) y **cambio masivo** en un rango de fechas y zona: turno, vehículo, conductor u ocupante, con validación previa y confirmación.
  - Los cambios de una misma modificación comparten lote: en la lista se ven como una fila («Varios» si mezclan tipos) y se deshacen juntos; desde la ventana de modificar se puede deshacer un solo cambio.
  - Todo cambio pide motivo, también el antiguo «Reemplazar»; para solo validar la disponibilidad no hace falta.
  - **Eliminar un cambio restablece los valores iniciales** (todo o nada): solo se puede si la programación sigue pendiente, no hay un cambio posterior del mismo dato y el valor anterior sigue disponible; si ya no queda ningún cambio, la programación vuelve a «Programado».

## Producción y operación

- **Entorno**: `.env.example` viene en modo `local`. En producción use `APP_ENV=production`, `APP_DEBUG=false` y cookies seguras (`SESSION_SECURE_COOKIE` se activa solo).
- **Administrador inicial**: en `local` se crea `admin@rsu.test` / `Admin12345` junto con datos de demostración. En producción el seeder exige `ADMIN_EMAIL` y `ADMIN_PASSWORD` (contraseña fuerte) y solo carga catálogos (funciones, turnos, ubigeo).
- **Tareas programadas**: el cierre de contratos vencidos (`contratos:cerrar-vencidos`) corre cada día a las 00:05. Agregue al cron: `* * * * * php artisan schedule:run`.
- **Recuperar acceso**: `php artisan admin:cambiar-clave correo@dominio` restablece la contraseña desde la consola. La recuperación por correo solo se ofrece si `MAIL_MAILER` no es `log`.
- **Seguimiento para miles de ciudadanos**: la app sigue el camión por `GET /api/vivo/{clave}` (sin sesión, sin datos personales), calculada una vez cada 2 segundos por recorrido y reutilizada por nginx en Docker; prueba de carga en `tests/carga/seguimiento.js`.
- **Seguimiento en vivo**: mapa con los recorridos que registra la app del conductor (posición, trayectoria, estado En ruta / Sin señal / Sin cerrar / Finalizado, observación y calificaciones), con filtros por fecha, turno y zona. Se actualiza solo cada 5 segundos pidiendo únicamente las ubicaciones nuevas; permiso `tracking.view`.
- **Gestión de usuarios (Avance 05)**: lista con foto, DNI, tipo y estado; alta y edición en ventana con todos los datos; tipo **Administrador** (acceso total, siempre queda uno activo) u **Operador** (solo lo que se le conceda). La pantalla **Permisos** (llave de cada fila) marca qué puede ver, crear, editar o eliminar en cada módulo (77 permisos `recurso.accion`); el menú y todas las rutas del panel respetan esos permisos. Un operador solo puede conceder permisos que él mismo tiene y no puede tocar cuentas de administradores.
    **Perfiles (plantillas) predefinidos**: Administrador, Jefe de operaciones, Planificador de rutas, Encargado de flota, Encargado de personal, Control de asistencia, Solo consulta y Personalizado. Cada uno trae los permisos (y por tanto las vistas del menú) de su puesto; al crear un usuario basta elegir el perfil. La pantalla «Perfiles de usuario» muestra qué ve cada uno y «Permisos» permite cargar una plantilla en las casillas o ajustar a medida. Usuarios de ejemplo en desarrollo: `jefe@`, `planificador@`, `flota@`, `personal@`, `asistencia@`, `consulta@rsu.test` (clave `Perfil12345`).
- **Pruebas y estilo**: `php artisan test` y `vendor/bin/pint`.

## Docker

El sistema corre en 4 contenedores definidos en `docker-compose.yml`:

| Servicio | Imagen | Función |
|---|---|---|
| `web` | `nginx:1.27-alpine` | Proxy inverso, recibe las visitas en el puerto 8080 |
| `app` | propia (se construye con el `Dockerfile`) | Laravel 12 + PHP 8.3 + Apache |
| `db` | `mysql:8.0` | Base de datos con volumen persistente |
| `phpmyadmin` | `phpmyadmin:5` | Administración de la base, solo en `127.0.0.1:8081` |

La imagen no contiene `.env` ni contraseñas: se reciben por variables de entorno y el archivo `.env` está fuera de Git.
Las cookies de sesión no son `Secure` por defecto para que el ingreso funcione por http; con HTTPS se define
`SESSION_SECURE_COOKIE=true`. Los pasos para levantarlo están en la [guía de despliegue](../GUIA_DESPLIEGUE.md).
