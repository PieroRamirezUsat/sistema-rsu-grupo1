# Guía de despliegue del Sistema RSU (web y aplicaciones móviles)

Sistema de Gestión de Residuos Sólidos Urbanos de la Municipalidad Distrital de José Leonardo Ortiz.
Esta guía permite instalar los tres proyectos y probarlos juntos con los usuarios de ejemplo.

| Carpeta | Qué es | Tecnología |
|---|---|---|
| `rsu-proyecto` | Panel web y API de las dos aplicaciones | Laravel 12, PHP, MySQL |
| `RSUMobile` | Aplicación del conductor | Flutter (Android) |
| `RSUClientMobile` | Aplicación del ciudadano | Flutter (Android) |

## Contenido

1. [Orden recomendado](#1-orden-recomendado)
2. [Descargar los proyectos](#2-descargar-los-proyectos)
3. [Desplegar la web](#3-desplegar-la-web) (Docker, XAMPP o Codespaces)
4. [Credenciales de prueba](#4-credenciales-de-prueba)
5. [Preparar los datos para probar las aplicaciones](#5-preparar-los-datos-para-probar-las-aplicaciones)
6. [Desplegar las aplicaciones móviles](#6-desplegar-las-aplicaciones-móviles)
7. [Prueba completa de los tres proyectos](#7-prueba-completa-de-los-tres-proyectos)
8. [Verificar los tres proyectos](#8-verificar-los-tres-proyectos)
9. [Problemas frecuentes](#9-problemas-frecuentes)

## 1. Orden recomendado

1. Descargar los proyectos.
2. Levantar la web con **una** de las tres opciones.
3. Ejecutar el comando que prepara la demostración móvil.
4. Compilar las dos aplicaciones indicando la dirección de la web.
5. Hacer la prueba completa.

### Qué hay que instalar en una computadora nueva

No hace falta instalar todo: depende de lo que se quiera hacer.

| Objetivo | Se instala | No se necesita |
|---|---|---|
| Levantar la web (opción A) | Docker Desktop | XAMPP, PHP, MySQL, Composer, Node, Git ni Flutter |
| Probar las aplicaciones en un teléfono | Solo el instalador (APK) de cada una, en un Android 7.0 o superior | Flutter ni Android Studio |
| Compilar o modificar las aplicaciones | Git, Flutter y Android Studio (sección 6), o GitHub Actions sin instalar nada (6.7) | XAMPP |
| Revisar cambios antes de publicarlos (sección 8) | Las herramientas de esa sección | Solo lo necesita quien modifica el código |

## 2. Descargar los proyectos

Los tres proyectos están en un solo repositorio. **Sin Git:** en la página del repositorio, **Code → Download ZIP**, descomprimir y trabajar en la carpeta `sistema-rsu-grupo1-main`. Con [Git](https://git-scm.com/downloads):

```bash
git clone https://github.com/PieroRamirezUsat/sistema-rsu-grupo1.git
cd sistema-rsu-grupo1
```

Los comandos de esta guía parten de esa carpeta.

## 3. Desplegar la web

| Opción | Cuándo usarla | Dirección resultante |
|---|---|---|
| [A. Docker](#opción-a-docker-recomendada) | La más rápida: no hace falta instalar PHP ni MySQL | `http://localhost:8080` |
| [B. XAMPP](#opción-b-instalación-local-con-xampp) | Equipo con PHP, Composer y MySQL | `http://127.0.0.1:8000` |
| [C. Codespaces](#opción-c-github-codespaces) | Sin instalar nada y con dirección HTTPS pública | `https://<nombre>-8080.app.github.dev` |

### Opción A: Docker (recomendada)

**Requisitos:** [Docker Desktop](https://www.docker.com/products/docker-desktop/) (o Docker Engine en Linux) con Docker Compose 2.23.1 o superior, conexión a internet y los puertos 8080 y 8081 libres.

En Windows, Docker Desktop necesita la virtualización activada en la computadora y WSL 2. Si pide WSL, abrir PowerShell como administrador, ejecutar `wsl --install` y reiniciar. Antes de continuar, Docker Desktop debe estar abierto y en estado **running**.

Todos los comandos de la web se ejecutan dentro de la carpeta `rsu-proyecto` (`cd rsu-proyecto`).

Si en la computadora **ya había una instalación** del sistema en Docker (por ejemplo, desde otra carpeta), no se crea un `.env` nuevo: se copia el `.env` anterior a `rsu-proyecto` y se continúa en el paso 2. La base de datos guardada conserva sus claves antiguas.

1. Crear el archivo `.env` con claves aleatorias.

   Windows (PowerShell):

   ```powershell
   powershell -ExecutionPolicy Bypass -File docker\crear-env.ps1
   ```

   Linux, macOS o Git Bash:

   ```bash
   sh docker/crear-env.sh
   ```

   El comando muestra **la contraseña del administrador**. También queda guardada en el archivo `.env`, en la línea `ADMIN_PASSWORD`.

2. Construir y levantar el sistema:

   ```bash
   docker compose up -d --build
   ```

   La primera vez tarda varios minutos. La opción `--build` es **obligatoria**: sin ella, Docker descarga una imagen publicada anteriormente que no incluye la API de las aplicaciones móviles.

3. Comprobar que los cuatro contenedores estén en ejecución:

   ```bash
   docker compose ps
   ```

4. Abrir http://localhost:8080 e ingresar con `admin@rsu.local` y la contraseña del paso 1.

| Dirección | Para qué sirve |
|---|---|
| http://localhost:8080 | Panel web |
| http://localhost:8080/api/health | Comprobar que la API responde |
| http://localhost:8081 | phpMyAdmin (usuario `rsu`, contraseña `DB_PASSWORD` del `.env`) |

Comandos útiles:

```bash
docker compose logs -f app     # ver los registros
docker compose down            # detener, conservando los datos
```

`docker compose down -v` borra también la base de datos y los archivos subidos.

### Opción B: Instalación local con XAMPP

**Requisitos:**

- PHP 8.2 o superior (el de [XAMPP](https://www.apachefriends.org/) sirve) con las extensiones `pdo_mysql`, `mbstring`, `openssl`, `fileinfo` y `zip`. La extensión `gd` solo hace falta para las pruebas automáticas de imágenes.
- [Composer 2](https://getcomposer.org/download/).
- MySQL 8 o MariaDB 10.4 o superior (el de XAMPP sirve).

**Pasos**, dentro de la carpeta `rsu-proyecto` (`cd rsu-proyecto`):

1. Encender **MySQL** desde el panel de XAMPP.

2. Instalar las dependencias:

   ```bash
   composer install
   ```

3. Crear el archivo de entorno y la clave de la aplicación. En Linux o macOS se usa `cp` en lugar de `copy`.

   ```bash
   copy .env.example .env
   php artisan key:generate
   ```

4. Crear la base de datos vacía, desde phpMyAdmin (http://localhost/phpmyadmin, con Apache encendido) o desde la consola de MySQL:

   ```sql
   CREATE DATABASE rsu_proyecto CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   ```

   El `.env.example` ya apunta a `127.0.0.1:3306`, usuario `root` sin contraseña (valores de XAMPP). Si el MySQL usa otros datos, se cambian en las líneas `DB_` del `.env`.

5. Crear las tablas y los datos de ejemplo:

   ```bash
   php artisan migrate --seed
   ```

6. Iniciar el servidor (la ventana se deja abierta):

   ```bash
   php artisan serve --host=0.0.0.0 --port=8000
   ```

7. Abrir http://127.0.0.1:8000 e ingresar con `admin@rsu.test` y `Admin12345`.

Si el comando `php` no se reconoce, se usa la ruta completa: `C:\xampp\php\php.exe artisan serve ...`

El panel funciona sin Node.js. Solo si se van a usar las pantallas propias de Jetstream (como la verificación de correo) se ejecuta además `npm ci` y `npm run build` (Node 20 o superior).

### Opción C: GitHub Codespaces

1. En la página de este repositorio, **Code → Codespaces → Create codespace on main**.
2. En la terminal del Codespace:

   ```bash
   cd rsu-proyecto
   sh docker/crear-env.sh
   docker compose up -d --build
   docker compose ps
   ```

3. En la pestaña **Ports**, abrir la dirección del puerto **8080** e ingresar con `admin@rsu.local` y la contraseña que mostró el primer comando.
4. Para que las aplicaciones móviles se puedan conectar: clic derecho sobre el puerto 8080 → **Port Visibility → Public**. La dirección tiene la forma `https://<nombre>-8080.app.github.dev`.

> **Advertencia:** con el puerto público, cualquier persona que tenga la dirección puede entrar usando las claves de ejemplo de esta guía. Se usa solo para la demostración, sin datos reales, y al terminar se vuelve a **Private**. No se publican los puertos 3306 ni 8081.

Un Codespace se apaga por inactividad. Mientras está apagado la dirección no responde; al encenderlo de nuevo se ejecuta `docker compose up -d`.

## 4. Credenciales de prueba

> Son claves **de demostración** y están publicadas en este documento. No se deben usar en un sistema con datos reales.

### Administrador del panel web

| Opción de despliegue | Correo | Contraseña |
|---|---|---|
| XAMPP (local) | `admin@rsu.test` | `Admin12345` |
| Docker y Codespaces | `admin@rsu.local` | La que se generó en `.env` (`ADMIN_PASSWORD`) |

En Docker, la contraseña se puede consultar con `docker exec rsu-app printenv ADMIN_PASSWORD` y cambiar con `docker exec -it rsu-app php artisan admin:cambiar-clave admin@rsu.local`.

### Usuarios del panel por perfil (todas las opciones)

| Perfil | Correo | Contraseña | Qué puede hacer |
|---|---|---|---|
| Jefe de operaciones | `jefe@rsu.test` | `Perfil12345` | Programa, cambia y supervisa rutas; consulta personal, flota y asistencia |
| Planificador de rutas | `planificador@rsu.test` | `Perfil12345` | Turnos, zonas, feriados, grupos, programaciones y cambios |
| Encargado de flota | `flota@rsu.test` | `Perfil12345` | Vehículos y sus catálogos |
| Encargado de personal | `personal@rsu.test` | `Perfil12345` | Personal, contratos, vacaciones y asistencias |
| Control de asistencia | `asistencia@rsu.test` | `Perfil12345` | Registra y corrige asistencias |
| Solo consulta | `consulta@rsu.test` | `Perfil12345` | Ve las listas y el dashboard sin modificar |
| Personalizado | `operador@rsu.test` | `Operador123` | Consulta de vehículos y programación |

### Aplicación del conductor

| Correo | Contraseña | Persona |
|---|---|---|
| `carlos.guerrero@conductor.test` | `secret123` | Carlos Guerrero (usuario que prepara el comando de la sección 5) |
| `fernando.ramirez@conductor.test` | `secret123` | Fernando Ramírez |

### Aplicación del ciudadano

No tiene usuarios creados de antemano: la cuenta se registra desde la propia aplicación (DNI de 8 dígitos, nombres, apellidos, correo, contraseña de 8 caracteres como mínimo y zona).

### Marcación de asistencia con DNI

En el panel, **Gestión de personal → Marcación DNI**. Todo el personal de ejemplo usa la clave `secret123`.

| DNI | Persona | Función |
|---|---|---|
| `12345678` | Carlos Guerrero | Conductor |
| `70000008` | Fernando Ramírez | Conductor |
| `80000019` | Miguel Gómez | Ayudante |
| `70000020` | Luis Torres Vega | Ayudante |
| `70000021` | Rosa Díaz Campos | Ayudante |

## 5. Preparar los datos para probar las aplicaciones

La aplicación del conductor solo permite **iniciar un recorrido** si existe una programación del turno que está en curso y todo su personal marcó asistencia. El siguiente comando deja eso listo para `carlos.guerrero@conductor.test`.

Los comandos se ejecutan dentro de la carpeta `rsu-proyecto`.

Con XAMPP:

```bash
php artisan db:seed --class=EscenarioMovilSeeder
```

Con Docker o Codespaces:

```bash
docker compose exec -u www-data app php artisan db:seed --class=EscenarioMovilSeeder --force
```

El resultado indica el turno, el vehículo y la **zona** que debe elegir el ciudadano. Por ejemplo:

```text
Listo: turno Tarde del 2026-11-27, zona «Zona Norte», vehículo CLO-008.
App del conductor: carlos.guerrero@conductor.test / secret123
App del ciudadano: regístrese y elija la zona «Zona Norte».
```

Se vuelve a ejecutar para repetir la prueba o cuando cambia el turno (Mañana 06:00 a 14:00, Tarde 14:00 a 22:00, Noche 22:00 a 06:00). Al repetirlo, el recorrido de prueba anterior de ese conductor se cierra o se reemplaza.

También se puede preparar a mano desde el panel: crear una programación de hoy en el turno actual para el conductor (**Programación**) y registrar la asistencia del conductor y sus ayudantes (**Marcación DNI** o **Asistencias**). El recorrido se puede iniciar desde 30 minutos antes del turno hasta que termina.

## 6. Desplegar las aplicaciones móviles

### 6.1 Requisitos

- [Git](https://git-scm.com/downloads) (Flutter también lo necesita).
- [Flutter](https://docs.flutter.dev/install) 3.47.9 (los proyectos exigen Dart 3.13.7 o superior).
- [Android Studio](https://developer.android.com/studio) con el SDK de Android.
- Un emulador de Android o un teléfono con **Depuración USB** activada.
- Conexión a internet y varios GB libres en disco para las descargas de la primera compilación.

### 6.2 Instalar Flutter y preparar Android Studio (una sola vez)

Los pasos son para Windows. Quien solo quiera probar las aplicaciones sin instalar Flutter puede usar la sección 6.7.

1. **Flutter.** Descargar [Flutter 3.47.9 para Windows](https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.47.9-stable.zip) (otras versiones y sistemas en el [archivo de versiones](https://docs.flutter.dev/install/archive)) y descomprimirlo de modo que quede la carpeta `C:\flutter`. Conviene una ruta sin espacios y fuera de `C:\Archivos de programa`.
2. **Variable Path.** En el buscador de Windows abrir **Editar las variables de entorno del sistema** → **Variables de entorno** → en **Path** (variables de usuario) → **Nuevo** → `C:\flutter\bin`. Cerrar y volver a abrir las terminales.
3. **Modo de desarrollador.** Flutter lo necesita en Windows para los complementos: ejecutar `start ms-settings:developers` y activar **Modo de desarrollador**.
4. **Android Studio.** Instalarlo con las opciones por defecto, que incluyen el SDK de Android.
5. **Herramientas del SDK.** Abrir **SDK Manager** (en la pantalla de bienvenida, **More Actions → SDK Manager**; con un proyecto abierto, **Tools → SDK Manager**), pestaña **SDK Tools**, marcar **Android SDK Command-line Tools (latest)** y pulsar **Apply**.
6. **Complementos.** En **Plugins** (en un proyecto abierto, **File → Settings → Plugins**), pestaña **Marketplace**, instalar **Flutter**, aceptar la instalación de **Dart** y reiniciar Android Studio.
7. **Comprobar.** En una terminal nueva, aceptar las licencias (responder `y`) y revisar el diagnóstico:

   ```bash
   flutter doctor --android-licenses
   flutter doctor
   ```

   Deben aparecer correctos **Flutter** y **Android toolchain**. Los avisos de Visual Studio no afectan a estas aplicaciones.

8. **Emulador.** En **Device Manager → Create Virtual Device**, elegir un teléfono (por ejemplo, **Medium Phone**), descargar una imagen del sistema y encenderlo con ▶. Para ver las dos aplicaciones a la vez se crea un segundo emulador de la misma forma (consume memoria; con un solo emulador también funciona).

### 6.3 Dirección del servidor

Cada aplicación necesita saber dónde está la web. Se usa el valor que corresponda, **sin `/api` ni `/` al final**:

| Dónde corre la aplicación | Web con XAMPP | Web con Docker |
|---|---|---|
| Emulador de Android en la misma PC | `http://10.0.2.2:8000` | `http://10.0.2.2:8080` |
| Teléfono en la misma red Wi-Fi | `http://<IP-de-la-PC>:8000` | `http://<IP-de-la-PC>:8080` |
| Cualquier teléfono o emulador, web en Codespaces | | `https://<nombre>-8080.app.github.dev` |

- La IP de la PC se obtiene con `ipconfig` (Dirección IPv4 del adaptador Wi-Fi). Si Windows pregunta por el firewall, se permite el acceso en redes privadas. Prueba: abrir `http://<IP-de-la-PC>:8000/up` en el navegador del teléfono.
- La dirección se indica al compilar con `--dart-define=API_URL=...`. También se cambia dentro de la aplicación con el icono de **engranaje** de la pantalla de ingreso.
- Si no se indica ninguna, las aplicaciones usan `http://10.0.2.2:8000` (emulador con la web en XAMPP). Para un teléfono, Docker o Codespaces se debe indicar la propia.

### 6.4 Ejecutar desde Android Studio

Cada aplicación es un proyecto distinto y se abre por separado. La web debe estar encendida (sección 3) y los datos preparados (sección 5).

1. **File → Open** (o **Open** en la pantalla de bienvenida) y elegir la carpeta `sistema-rsu-grupo1\RSUMobile`. Se selecciona esa carpeta, no la raíz del repositorio ni la subcarpeta `android`.
2. Repetir con `sistema-rsu-grupo1\RSUClientMobile` y elegir **New Window**, para tener las dos abiertas.
3. Si Android Studio pide el SDK: **File → Settings → Languages & Frameworks → Flutter** → **Flutter SDK path** = `C:\flutter`.
4. En cada ventana, pulsar **Pub get** en el aviso superior, o ejecutar en la pestaña **Terminal**:

   ```bash
   flutter pub get
   ```

5. En cada ventana, **Run → Edit Configurations** → configuración `main.dart` → en **Additional run args** escribir la dirección de la web según la tabla de la sección 6.3. Para un emulador con la web en XAMPP:

   ```text
   --dart-define=API_URL=http://10.0.2.2:8000
   ```

6. En la barra superior elegir el emulador o el teléfono y pulsar **Run ▶**. La primera compilación descarga componentes y tarda varios minutos.

| Proyecto | Aplicación que se instala | Cómo ingresar |
|---|---|---|
| `RSUMobile` | Conductor | Usuario de la sección 4 |
| `RSUClientMobile` | Ciudadano | Crear una cuenta desde la propia aplicación |

### 6.5 Ejecutar desde la terminal

Alternativa sin abrir Android Studio, con el emulador encendido o el teléfono conectado (`flutter devices` lo muestra).

Conductor:

```bash
cd RSUMobile
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:8000
```

Ciudadano (en otra terminal):

```bash
cd RSUClientMobile
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:8000
```

Las dos aplicaciones se pueden instalar en el mismo emulador o teléfono. Con dos dispositivos, se indica cuál usar con `flutter run -d <id>` (el identificador lo muestra `flutter devices`).

**Ubicación en el emulador.** El emulador arranca lejos de Chiclayo. Para situarlo dentro de la Zona Norte: botón **⋮ (Extended controls) → Location**, latitud `-6.7540` y longitud `-79.8375`, o con el comando (primero la longitud):

```bash
adb emu geo fix -79.8375 -6.7540
```

Para simular que el camión avanza se envían varios puntos, cambiando un poco la longitud cada pocos segundos.

### 6.6 Generar los instaladores (APK)

En cada carpeta:

```bash
flutter build apk --release --dart-define=API_URL=http://<IP-de-la-PC>:8000
```

El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`. Se copia al teléfono y se instala permitiendo la instalación de aplicaciones de origen desconocido (si Play Protect avisa, **Más detalles → Instalar de todos modos**), o con `adb install build/app/outputs/flutter-apk/app-release.apk`. Estos APK están firmados con la clave de depuración: sirven para pruebas, no para publicar en Google Play.

### 6.7 Alternativa: compilar el APK con GitHub Actions

Sirve para obtener el APK sin instalar Flutter.

1. En el repositorio, pestaña **Actions**.
2. Elegir **APK app del conductor** o **APK app del ciudadano** → **Run workflow**.
3. En `api_url`, escribir la dirección de la web: una dirección `https://` (por ejemplo, la de Codespaces) o `http://10.0.2.2:8000` para el emulador (`http://10.0.2.2:8080` con Docker).
4. Al terminar, descargar el archivo adjunto de la ejecución (se conserva 30 días).

Para ejecutar el flujo se necesita permiso de escritura en el repositorio; cualquier otra persona puede hacer un *fork* y activarlo en su copia. En cualquier APK, la dirección se puede cambiar después con el engranaje de la pantalla de ingreso.

## 7. Prueba completa de los tres proyectos

| Paso | Dónde | Acción | Resultado esperado |
|---|---|---|---|
| 1 | Web | Ingresar como administrador | Se muestra el panel |
| 2 | Terminal | Ejecutar el comando de la sección 5 | Indica la zona de la demostración |
| 3 | Conductor | Ingresar con `carlos.guerrero@conductor.test` | Aparece la programación de hoy con la asistencia completa |
| 4 | Conductor | **Iniciar recorrido**, confirmar y permitir la ubicación | El recorrido queda en curso y registra puntos cada 5 segundos |
| 5 | Ciudadano | Registrarse y elegir la zona indicada en el paso 2 | Se listan las programaciones de la zona |
| 6 | Ciudadano | Abrir la programación de hoy y tocar **Ver recorrido en mapa** | Se ve el camión y su trayectoria |
| 7 | Web | Abrir **Programación → Seguimiento en vivo** | Se ve el mismo camión en el mapa, con su trayectoria, y la pantalla se actualiza sola |
| 8 | Conductor | **Finalizar recorrido** con una observación | El recorrido pasa al historial y en la web figura **Finalizado** |
| 9 | Ciudadano | En el historial, abrir el recorrido y calificarlo | La calificación queda registrada (una sola vez) y se ve en la ficha de la web |

### Seguimiento en vivo en la web

La pantalla muestra los recorridos del día (se puede filtrar por fecha, turno y zona). También se llega con el botón **Ver recorrido** de la lista de programaciones y del dashboard.

| Estado | Significado |
|---|---|
| En ruta | Llegan ubicaciones del conductor |
| Sin señal | El recorrido sigue abierto, pero hace más de 30 segundos que no llega una ubicación |
| Sin cerrar | El turno terminó y el conductor no finalizó el recorrido |
| Finalizado | Cerrado desde la app; muestra la observación y las calificaciones |

La ven el administrador y los perfiles Jefe de operaciones, Planificador de rutas, Encargado de flota y Solo consulta (permiso `tracking.view`; a otros usuarios se les concede en **Permisos**). En una instalación anterior se activa con `php artisan migrate` (Docker lo ejecuta al levantar con `--build`).

### Muchos ciudadanos a la vez

Todos los que siguen un camión piden la misma dirección, `/api/vivo/<clave>`, que se calcula una vez cada 2 segundos y no una vez por teléfono:

| Despliegue | Quién reutiliza la respuesta | Efecto |
|---|---|---|
| Docker o Codespaces | nginx (microcaché) y Laravel | A Laravel llega como máximo una petición cada 2 segundos por recorrido |
| XAMPP | Solo Laravel (caché en archivos) | La base de datos se consulta una vez cada 2 segundos, pero cada petición pasa por PHP |

- La clave la entrega el seguimiento con sesión y solo mientras el camión está en ruta. La respuesta no lleva datos personales.
- Requiere la versión de la app del ciudadano de este repositorio. Un APK anterior sigue funcionando con la consulta antigua, que es más pesada.
- En una instalación anterior: `docker compose up -d --build --force-recreate` (la configuración de nginx cambió) o, en XAMPP, `php artisan migrate`.
- Para miles de usuarios reales también hace falta un proveedor de mapas propio o contratado: los servidores gratuitos de OpenStreetMap no admiten un uso pesado.

**Prueba de carga** (opcional, con un recorrido en curso y Docker levantado), desde `rsu-proyecto`:

```bash
docker run --rm -i -e BASE=http://host.docker.internal:8080 -e RUTA=/api/vivo/<clave> -e CIUDADANOS=1000 grafana/k6 run - < tests/carga/seguimiento.js
```

La `<clave>` aparece en `en_vivo.ruta` de la respuesta de `GET /api/ciudadano/programaciones/{id}/seguimiento`. En PowerShell se usa `Get-Content tests/carga/seguimiento.js | docker run ...`.

## 8. Verificar los tres proyectos

Antes de publicar cambios, `verificar.py` busca errores y fallas de seguridad en la web y en las dos aplicaciones.

**Requisitos:** Python 3.9 o superior, Git, Node, Flutter (sección 6.2), PHP 8.2 y Docker Desktop abierto. La primera vez, preparar la web desde `rsu-proyecto`:

```bash
composer install
cp .env.example .env
php artisan key:generate
```

En PowerShell, `cp` funciona igual. Si ya existe un `.env`, no copiar encima. Después, desde la carpeta principal del repositorio:

```bash
python verificar.py
```

| Opción | Qué hace |
|---|---|
| (ninguna) | Revisión completa, incluida la integración entre los tres proyectos |
| `--rapido` | Sin Docker: repositorio, pruebas de la web y de las aplicaciones |
| `--carga 1000` | Añade una prueba de carga con 1000 ciudadanos |
| `--apk` | Compila además los dos instaladores |

| Grupo | Comprobaciones |
|---|---|
| Repositorio | Sin archivos `.env`, claves, tokens, instaladores ni conflictos sin resolver |
| Web | Pruebas automáticas (incluidos permisos de todas las rutas y límites de ingreso), estilo del código y JavaScript |
| Aplicaciones | `flutter analyze` y `flutter test` en las dos |
| Seguridad | Dependencias con fallas conocidas (osv-scanner), secretos en el historial (gitleaks) y configuración de despliegue |
| Integración | Levanta una web nueva en Docker, hace un recorrido completo como conductor, ciudadano y administrador, y confirma que cada aplicación entiende las respuestas del servidor |

La integración usa un proyecto de Docker aparte (`rsu-verificacion`, puerto 8095) que se borra al terminar: no modifica una instalación existente ni sus datos. La primera ejecución descarga imágenes y tarda varios minutos.

El resultado final es **APROBADO** (nada falló), **INCOMPLETO** (alguna comprobación se omitió) o **NO PUBLICAR** (hay fallas, con el detalle de cada una). Una revisión aprobada reduce el riesgo, pero no reemplaza probar las pantallas en un dispositivo ni una auditoría de seguridad profesional.

## 9. Problemas frecuentes

| Síntoma | Solución |
|---|---|
| La aplicación no se conecta | Revisar la dirección con el engranaje, que la web esté encendida y que el teléfono esté en la misma red. En el emulador `localhost` no sirve: se usa `10.0.2.2` |
| La aplicación sigue usando una dirección anterior | La dirección guardada tiene prioridad: cambiarla con el engranaje |
| `flutter` no se reconoce como comando | Revisar `C:\flutter\bin` en la variable Path y abrir una terminal nueva |
| Android Studio no muestra **Run ▶** de Flutter o pide el SDK de Dart | Instalar el complemento Flutter, indicar `C:\flutter` como SDK y abrir la carpeta de la aplicación, no la raíz |
| `cmdline-tools component is missing` | Instalar **Android SDK Command-line Tools** (sección 6.2, paso 5) |
| `Building with plugins requires symlink support` | Activar el **Modo de desarrollador** de Windows (sección 6.2, paso 3) |
| La compilación falla con `different roots` en Windows | Clonar el repositorio en la misma unidad donde está la caché de Flutter (normalmente `C:`) |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Desinstalar la aplicación que ya está en el dispositivo (por ejemplo, un APK de GitHub Actions) y volver a ejecutar |
| Errores de certificado al descargar paquetes o Gradle | Un antivirus que analiza HTTPS puede causarlos: pausar ese análisis durante la descarga y volver a activarlo |
| Docker: la aplicación móvil recibe error 404 o «The route api/... could not be found» | La web en ejecución es una versión anterior (se levantó sin `--build`). Ejecutar `docker compose up -d --build --force-recreate` |
| Docker: la web no conecta con la base después de cambiar de carpeta | Usar el `.env` de la instalación anterior (sección 3, opción A) |
| Docker: el puerto 8080 está ocupado | Cambiar `WEB_PORT` y `APP_URL` en el `.env` y repetir `docker compose up -d` |
| Docker: no se puede ingresar | La contraseña del administrador se crea solo la primera vez: usar `admin:cambiar-clave` (sección 4) |
| Docker: faltan los usuarios por perfil (había una instalación anterior) | `docker compose exec -u www-data app php artisan db:seed --class=UsuarioOperadorDemoSeeder --force` |
| El mapa de la aplicación se ve gris | Mover el mapa con el dedo. Si sigue gris, revisar la conexión a internet |
| En el emulador no cargan los mapas y la PC tiene un antivirus que analiza HTTPS (por ejemplo, Avast) | El emulador rechaza ese certificado: probar en un teléfono físico o pausar el análisis HTTPS durante la prueba y volver a activarlo |
| La app del conductor dice que no puede leer el GPS | Activar la ubicación del dispositivo y, en el emulador, aceptar el aviso **Location Accuracy** |
| «Iniciar recorrido» deshabilitado | Falta la programación o la asistencia del turno en curso: repetir la sección 5 |
| El ciudadano no ve el recorrido | Debe elegir la misma zona de la programación (**Perfil → cambiar de zona**) |
| `could not find driver` | Activar `extension=pdo_mysql` en `php.ini` |
| `Access denied for user 'root'` o `Unknown database` | Revisar las líneas `DB_` del `.env` y que la base `rsu_proyecto` exista |
| `SQLSTATE[HY000] [2002]` | MySQL no está encendido o el puerto es otro |
| Los cambios del `.env` no se aplican | Ejecutar `php artisan config:clear` y reiniciar el servidor |
| Demasiados intentos (error 429) | Esperar un minuto. Si no se quita y antes se adelantó el reloj de la computadora o del servidor, ejecutar `php artisan cache:clear` |
