# Sistema de Gestión de Residuos Sólidos Urbanos (RSU)

Sistema web y aplicaciones móviles para la Municipalidad Distrital de José Leonardo Ortiz.
Proyecto del curso **Tópicos Avanzados en Desarrollo de Software** (USAT).

## Pasos para desplegar

### 👉 [Guía de despliegue de la web y las dos aplicaciones](GUIA_DESPLIEGUE.md)

Incluye la instalación de la web (Docker, XAMPP o GitHub Codespaces), la instalación de Flutter, la ejecución de
las dos aplicaciones desde Android Studio o la terminal, las credenciales de prueba y una prueba completa de los
tres proyectos.

## Proyectos

| Carpeta | Qué es | Tecnología |
|---|---|---|
| [`rsu-proyecto`](rsu-proyecto) | Panel web y API de las aplicaciones | Laravel 12, PHP, MySQL, Docker |
| [`RSUMobile`](RSUMobile) | Aplicación del conductor: programación del día, recorrido con GPS e historial | Flutter (Android) |
| [`RSUClientMobile`](RSUClientMobile) | Aplicación del ciudadano: su zona, seguimiento del camión en vivo y calificación | Flutter (Android) |

Las dos aplicaciones consumen la API de la web y comparten su base de datos: lo que se registra en el panel
(zonas, programaciones, asistencias) se ve en las aplicaciones.

## Integrantes (Grupo 1)

| Integrante | GitHub |
|---|---|
| Ramirez Chavez, Piero Martin | [@PieroRamirezUsat](https://github.com/PieroRamirezUsat) |
| Portocarrero Diaz, Adrian Piero | [@adriannportok](https://github.com/adriannportok) |
| Bustamante Sanchez, Davist Edu | [@davistedubustamante](https://github.com/davistedubustamante) |
| Fernandez Alva, Edu | [@Ed-Ponk](https://github.com/Ed-Ponk) |
| Bardales Rueda, Segundo Juan Jose | [@SegundoBR](https://github.com/SegundoBR) |
