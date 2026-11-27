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
8. [Problemas frecuentes](#8-problemas-frecuentes)

## 1. Orden recomendado

1. Descargar los proyectos.
2. Levantar la web con **una** de las tres opciones.
3. Ejecutar el comando que prepara la demostración móvil.
4. Compilar las dos aplicaciones indicando la dirección de la web.
5. Hacer la prueba completa.

## 2. Descargar los proyectos

Se necesita [Git](https://git-scm.com/downloads). Los tres proyectos están en un solo repositorio:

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

Todos los comandos de la web se ejecutan dentro de la carpeta `rsu-proyecto` (`cd rsu-proyecto`).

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

- [Flutter](https://docs.flutter.dev/get-started/install) 3.47.9 (los proyectos exigen Dart 3.13.7 o superior).
- [Android Studio](https://developer.android.com/studio) con el SDK de Android.
- Un emulador de Android o un teléfono con **Depuración USB** activada.

Comprobar la instalación y aceptar las licencias:

```bash
flutter doctor
flutter doctor --android-licenses
```

### 6.2 Dirección del servidor

Cada aplicación necesita saber dónde está la web. Se usa el valor que corresponda, **sin `/api` ni `/` al final**:

| Dónde corre la aplicación | Web con XAMPP | Web con Docker |
|---|---|---|
| Emulador de Android en la misma PC | `http://10.0.2.2:8000` | `http://10.0.2.2:8080` |
| Teléfono en la misma red Wi-Fi | `http://<IP-de-la-PC>:8000` | `http://<IP-de-la-PC>:8080` |
| Cualquier teléfono o emulador, web en Codespaces | | `https://<nombre>-8080.app.github.dev` |

- La IP de la PC se obtiene con `ipconfig` (Dirección IPv4 del adaptador Wi-Fi). Si Windows pregunta por el firewall, se permite el acceso en redes privadas. Prueba: abrir `http://<IP-de-la-PC>:8000/up` en el navegador del teléfono.
- La dirección se indica al compilar con `--dart-define=API_URL=...`. También se cambia dentro de la aplicación con el icono de **engranaje** de la pantalla de ingreso.
- La dirección que traen las aplicaciones por defecto es de un Codespace temporal que puede no estar disponible, por lo que **siempre se debe indicar la propia**.

### 6.3 Ejecutar en el emulador o en el teléfono

Con el emulador encendido o el teléfono conectado (`flutter devices` lo muestra).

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

Las dos aplicaciones se pueden instalar en el mismo emulador o teléfono.

En Android Studio se puede abrir cada carpeta como proyecto y agregar `--dart-define=API_URL=...` en **Run → Edit Configurations → Additional run args**.

**Ubicación en el emulador.** El emulador arranca lejos de Chiclayo. Para situarlo dentro de la Zona Norte: botón **⋮ (Extended controls) → Location**, latitud `-6.7540` y longitud `-79.8375`, o con el comando (primero la longitud):

```bash
adb emu geo fix -79.8375 -6.7540
```

Para simular que el camión avanza se envían varios puntos, cambiando un poco la longitud cada pocos segundos.

### 6.4 Generar los instaladores (APK)

En cada carpeta:

```bash
flutter build apk --release --dart-define=API_URL=http://<IP-de-la-PC>:8000
```

El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`. Se copia al teléfono y se instala permitiendo la instalación de aplicaciones de origen desconocido, o con `adb install build/app/outputs/flutter-apk/app-release.apk`. Estos APK están firmados con la clave de depuración: sirven para pruebas, no para publicar en Google Play.

### 6.5 Alternativa: compilar el APK con GitHub Actions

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
| 7 | Conductor | **Finalizar recorrido** con una observación | El recorrido pasa al historial |
| 8 | Ciudadano | En el historial, abrir el recorrido y calificarlo | La calificación queda registrada (una sola vez) |

## 8. Problemas frecuentes

| Síntoma | Solución |
|---|---|
| La aplicación no se conecta | Revisar la dirección con el engranaje, que la web esté encendida y que el teléfono esté en la misma red. En el emulador `localhost` no sirve: se usa `10.0.2.2` |
| La aplicación sigue usando una dirección anterior | La dirección guardada tiene prioridad: cambiarla con el engranaje |
| Docker: la aplicación móvil recibe error 404 | Se levantó sin `--build`. Ejecutar `docker compose up -d --build` |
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
| Demasiados intentos (error 429) | Esperar un minuto |
