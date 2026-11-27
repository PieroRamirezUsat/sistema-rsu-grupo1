# RSU Conductor (Avance 06)

> Instalación y despliegue: [guía del repositorio](../GUIA_DESPLIEGUE.md).

Aplicación móvil en Flutter para los conductores del Sistema de Gestión de Residuos Sólidos.
Consume la API del sistema web ([`rsu-proyecto`](../rsu-proyecto)).

## Pantallas

| # | Pantalla | Qué hace |
|---|----------|----------|
| 1 | Login | Correo y contraseña del conductor (la misma clave de marcación registrada en *Personal*). Sin registro. |
| 2 | Mis programaciones | Programaciones pendientes del conductor, ordenadas por fecha. |
| 3 | Programación de hoy | Zona, vehículo, ayudantes, turno y asistencia del personal. **Iniciar recorrido** solo se habilita si todos marcaron asistencia en ese turno. |
| 4 | Validación de asistencia | Confirmación «¡Todo el personal ha asistido!» antes de iniciar. |
| 5 | Recorrido en curso | Registra la ubicación cada 5 segundos y la dibuja en el mapa (OpenStreetMap). Sigue registrando con la pantalla bloqueada. |
| 6-7 | Finalizar recorrido | Observación obligatoria (máx. 500) y confirmación; registra la hora de fin y detiene el GPS. |
| 8 | Historial de recorridos | Recorridos realizados y su estado. |
| 9 | Detalle del recorrido | Trayectoria real con inicio y fin, datos del servicio y observación. |

Si se pierde la señal, la app guarda las ubicaciones y las envía juntas cuando vuelve la conexión.

## Requisitos

- Flutter 3.47.9 (el proyecto exige Dart 3.13.7 o superior) y Android Studio (para el SDK de Android).
- Un celular Android con **Depuración USB** activada (Ajustes → Acerca del teléfono → tocar 7 veces «Número de compilación» → Opciones de desarrollador → Depuración USB).
- El sistema web corriendo en tu PC con las migraciones aplicadas.

## 1. Levantar el sistema web para el celular

El celular y la PC deben estar en la **misma red Wi-Fi**. En la carpeta `rsu-proyecto`:

```bash
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

Busca la IP de tu PC con `ipconfig` (en «Adaptador de LAN inalámbrica Wi-Fi» → «Dirección IPv4», por ejemplo `192.168.1.50`).
Si Windows pregunta por el firewall, permite el acceso en **redes privadas**.

Prueba desde el navegador del celular: `http://192.168.1.50:8000/up` debe responder.

## 2. Ejecutar la app

```bash
flutter pub get
flutter run --dart-define=API_URL=http://192.168.1.50:8000
```

La dirección del servidor también se puede cambiar dentro de la app con el engranaje de la pantalla de login.

Para generar el instalador: `flutter build apk --release --dart-define=API_URL=http://192.168.1.50:8000`
(queda en `build/app/outputs/flutter-apk/app-release.apk`).

## 3. Datos para la demo

1. En el sistema web crea (o usa del seeder) un **conductor** con correo, por ejemplo `carlos.guerrero@conductor.test` / `secret123`.
2. Crea una **programación de hoy** para ese conductor, en el turno actual.
3. Marca la **asistencia** del conductor y sus ayudantes en ese turno.
4. En la app: login → Programación de hoy → Iniciar recorrido → camina o maneja unos minutos → Finalizar (con observación) → Historial → Detalle.

El recorrido se puede iniciar desde 30 minutos antes del turno hasta que termina (`config/proyecto.php` → `recorridos`).

## Estructura

```
lib/
  main.dart                  arranque, idioma español y sesión guardada
  core/                      tema (colores) y formatos de fecha/hora
  models/modelos.dart        Programacion, Recorrido, Conductor...
  services/api.dart          cliente HTTP de /api/conductor
  services/sesion.dart       token, conductor y servidor guardados en el teléfono
  services/rastreo.dart      GPS cada 5 s con envío en lotes y reintento
  screens/                   una pantalla por mockup
  widgets/                   tarjetas, diálogos y el mapa
```
