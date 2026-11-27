# RSU Ciudadano — Avance 07

> Instalación y despliegue: [guía del repositorio](../GUIA_DESPLIEGUE.md).

App móvil (Flutter, Android) para los **ciudadanos** del Sistema de Gestión de Residuos Sólidos. Consume la API
`/api/ciudadano/...` del sistema principal ([**rsu-proyecto**](../rsu-proyecto)).

## Qué hace

| Pantalla | Qué muestra | Endpoint |
|---|---|---|
| Login | Ingreso con correo y contraseña | `POST login` |
| Registro | DNI, nombres, apellidos, correo, contraseña y zona | `POST registro` |
| Seleccionar zona | Mapa con las zonas, «Encontrar mi ubicación», foto, descripción y sectores de la zona | `GET zonas`, `GET zonas/ubicacion` |
| Mis programaciones | Recolecciones de **mi zona**, por mes, con actualización automática (30 s) | `GET programaciones?mes=AAAA-MM` |
| Detalle de programación | Zona en el mapa, turno, vehículo, sectores y acceso al seguimiento | `GET programaciones/{id}` |
| Seguimiento en vivo | Camión, trayectoria y mi ubicación; consulta cada 5 s; aviso de «sin señal» y de fin del recorrido | `GET programaciones/{id}/seguimiento?desde_id=` |
| Calificar servicio | 1–5 estrellas y comentario (máx. 500). **Una sola vez por recorrido** | `POST recorridos/{id}/calificacion` |
| Historial | Recorridos completados de mi zona, mi calificación y el promedio | `GET recorridos` |
| Detalle del recorrido | Trayectoria completa, horas, duración y calificación | `GET recorridos/{id}` |
| Perfil | Mis datos, cambiar de zona, cerrar sesión | `GET perfil`, `PUT perfil/zona`, `POST logout` |

## Reglas que respeta

- El ciudadano **solo ve su zona** (programaciones y recorridos de otras zonas responden 404).
- Solo se puede calificar un recorrido **completado** de la propia zona, una vez.
- No se muestran datos personales del personal (nombre, DNI, correo del conductor o ayudantes).
- Los ciudadanos viven en su propia tabla (`citizens`), **no** en `users`: nunca pueden entrar al panel web.
  El token del ciudadano no sirve en la API del conductor y el del conductor no sirve aquí.
- Si la ubicación cae en el borde de varias zonas, la app pide elegir; si cae fuera de todas, lo avisa y se elige en el mapa.
- Los sectores y la foto de cada zona los carga el administrador en el panel web (Zonas → editar). Si no hay, la app lo indica.

## Cómo ejecutarla

1. En **rsu-proyecto**: `php artisan migrate` y levantar el servidor
   (`php -S 0.0.0.0:8000 -t public vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php` o el que ya usa).
2. En esta carpeta: `flutter pub get`.
3. Ejecutar indicando la dirección del servidor:
   - Emulador de Android: `flutter run --dart-define=API_URL=http://10.0.2.2:8000`
   - Teléfono físico (misma red Wi‑Fi): `flutter run --dart-define=API_URL=http://<IP-de-la-PC>:8000`
   - También se puede cambiar desde el ícono ⚙ de la pantalla de ingreso.
4. Pruebas: `flutter test` y `flutter analyze`.

En Android Studio: *Run → Edit Configurations → Additional run args* → `--dart-define=API_URL=http://10.0.2.2:8000`.

## Estructura

```
lib/
  main.dart            arranque, sesión y tema
  core/                colores/tema y formatos de fecha
  models/modelos.dart  modelos (misma forma que el JSON de la API)
  services/            api.dart (cliente HTTP), sesion.dart (token guardado), ubicacion.dart (GPS puntual)
  widgets/             tarjetas, avisos, mapa (OpenStreetMap) y estados
  screens/             las pantallas de la tabla de arriba
test/modelos_test.dart lectura de las respuestas de la API
```

El mapa usa OpenStreetMap (requiere internet). La ubicación del teléfono solo se pide al tocar «Encontrar mi ubicación»
y al abrir el seguimiento; si no se da permiso, la app funciona igual.
