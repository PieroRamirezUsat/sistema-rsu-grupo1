# Plan de pruebas — App RSU Conductor · Parte A

**Responsable:** Persona A
**Alcance:** todo lo que el conductor ve **antes** de salir a la ruta: Login, Mis programaciones, Programación de hoy y Validación de asistencia (pantallas 1 a 4).
La Parte B (recorrido, finalizar e historial) está en `PRUEBAS_PERSONA_B.md`.

Marca cada caso con `[x]` al probarlo y anota las fallas en la tabla del final.

---

## 0. Preparación

**Backend** (en la carpeta `rsu-proyecto\public`, con MySQL de XAMPP encendido):

```
php -S 0.0.0.0:8000 ..\vendor\laravel\framework\src\Illuminate\Foundation\resources\server.php
```

**URL en la app:** `http://10.0.2.2:8000` en el emulador, o `http://IP_DE_LA_PC:8000` en un celular real conectado al mismo Wi-Fi.

**Datos a crear en el sistema web** (`http://localhost:8000`, con cuenta de admin):

- [ ] Conductor 1 con correo y contraseña conocidos, con DNI, licencia y teléfono llenos (se ven en "Mi perfil")
- [ ] Conductor 1: programación de **hoy** en el turno actual, con vehículo, zona y al menos 2 ayudantes
- [ ] Conductor 1: programación en una fecha **futura**
- [ ] Asistencia de hoy del conductor 1 y sus ayudantes: primero con **un ayudante sin marcar**, después completa
- [ ] Conductor 2 **sin** programación para hoy

> Si A y B prueban a la vez sobre el mismo backend, cada uno usa su **propio conductor**: el recorrido que inicia uno cambia lo que ve el otro.

---

## 1. Login (pantalla 1)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| A1 | Tocar ⚙ y poner `10.0.2.2:8000` sin `http://`. Luego `http://10.0.2.2:8000` | Primero avisa que debe empezar con http:// o https://. Luego muestra "Servidor: …" | [ ] |
| A2 | Tocar Ingresar sin llenar nada | "Ingrese su correo." y "Ingrese su contraseña." | [ ] |
| A3 | Correo mal escrito: `carlos@` | "Ingrese un correo válido." | [ ] |
| A4 | Contraseña incorrecta | Recuadro rojo con el mensaje del servidor, no entra | [ ] |
| A5 | Entrar con una cuenta que no es conductor (por ejemplo el admin) | No debe entrar | [ ] |
| A6 | Tocar el ojo de la contraseña | Muestra y oculta la clave | [ ] |
| A7 | Detener el backend e intentar entrar | "No se pudo conectar con el servidor…" | [ ] |
| A8 | Login correcto | Abre "Mis Programaciones" con nombre y DNI del conductor | [ ] |
| A9 | Cerrar la app por completo y volver a abrirla | Entra directo, sin pedir login | [ ] |

## 2. Mis programaciones (pantalla 2)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| A10 | Ver la lista | La de hoy (insignia "Hoy") y la futura, ordenadas por fecha, con zona, vehículo y turno | [ ] |
| A11 | Deslizar hacia abajo | Recarga la lista | [ ] |
| A12 | Tocar la programación futura | Detalle con "Programación pendiente" y el botón de iniciar desactivado | [ ] |
| A13 | Tocar Mi perfil (icono de persona) | DNI, licencia, correo y teléfono correctos | [ ] |
| A14 | Abrir el menú lateral | Mis programaciones, Programación de hoy e Historial abren su pantalla | [ ] |
| A15 | Cerrar sesión (desde el menú y desde Mi perfil) | Vuelve al login; al reabrir la app pide login | [ ] |
| A16 | Entrar con el conductor 2 | "No tiene programaciones pendientes." | [ ] |

## 3. Programación de hoy y validación de asistencia (pantallas 3 y 4)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| A17 | Conductor 2 → Programación de hoy | "No hay programación para hoy" | [ ] |
| A18 | Conductor 1 → Programación de hoy | Fecha, zona, vehículo con placa, ayudantes y turno coinciden con el sistema web | [ ] |
| A19 | Con un ayudante sin asistencia | Ese ayudante sale "Ausente" en rojo; INICIAR RECORRIDO desactivado, con el motivo en ámbar | [ ] |
| A20 | Completar la asistencia en el sistema web y deslizar para recargar | Todos "Presente" y el botón se activa | [ ] |
| A21 | Programación de un turno que empieza en más de 30 minutos | Botón desactivado | [ ] |
| A22 | Tocar INICIAR RECORRIDO y luego Cancelar | Aparece "¡Todo el personal ha asistido!"; con Cancelar no pasa nada | [ ] |
| A23 | Negar el permiso de ubicación | "Debe permitir el acceso a la ubicación…" y no inicia | [ ] |
| A24 | Con el GPS apagado (celular real) | "Active la ubicación (GPS) del teléfono…" | [ ] |

Al terminar A24, deja la programación de hoy lista para iniciar: ahí empieza la Parte B.

---

## 4. Ensayo de la exposición (con B)

A presenta los pasos 1 a 4; B presenta los pasos 5 a 8. Uno maneja el sistema web en la PC y el otro la app.

1. **Sistema web (A):** mostrar la programación de hoy con un ayudante sin asistencia
2. **App (A):** login → Mis programaciones → Programación de hoy, con el botón desactivado
3. **Sistema web (A):** marcar la asistencia que falta
4. **App (A):** recargar → botón activo → "¡Todo el personal ha asistido!"
5. **App (B):** iniciar → mapa dibujando la ruta
6. **App (B):** modo avión y envío de ubicaciones al volver la señal
7. **App (B):** finalizar con observación → detalle con inicio, fin y trayectoria
8. **App y sistema web (B):** historial en la app y el mismo recorrido visto como admin

## 5. Registro de errores

| Caso | Qué pasó | Captura / error | Corregido |
|------|----------|-----------------|-----------|
|  |  |  |  |
|  |  |  |  |
|  |  |  |  |
