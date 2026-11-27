# Plan de pruebas — App RSU Conductor · Parte B

**Responsable:** Persona B
**Alcance:** todo lo que pasa **durante y después** del recorrido: Recorrido en curso, Finalizar, Historial y Detalle (pantallas 5 a 9).
La Parte A (login, programaciones y asistencia) está en `PRUEBAS_PERSONA_A.md`.

Marca cada caso con `[x]` al probarlo y anota las fallas en la tabla del final.

---

## 0. Preparación

**Backend** (en la carpeta `rsu-proyecto\public`, con MySQL de XAMPP encendido):

```
php -S 0.0.0.0:8000 ..\vendor\laravel\framework\src\Illuminate\Foundation\resources\server.php
```

**URL en la app:** `http://10.0.2.2:8000` en el emulador, o `http://IP_DE_LA_PC:8000` en un celular real conectado al mismo Wi-Fi.

**Datos a crear en el sistema web** (`http://localhost:8000`, con cuenta de admin):

- [ ] Un conductor con correo y contraseña conocidos
- [ ] Programación de **hoy** para ese conductor, en el turno actual, con vehículo, zona y ayudantes
- [ ] Asistencia de hoy **completa** (conductor y ayudantes), para que se pueda iniciar
- [ ] Un segundo conductor **sin** recorridos (para el historial vacío)

**GPS:** conviene usar un **celular real** para probar la pantalla bloqueada. En el emulador, la ruta se simula en `⋯ → Location → Routes → Play route`.

> Si A y B prueban a la vez sobre el mismo backend, cada uno usa su **propio conductor**.

---

## 1. Recorrido en curso (pantalla 5)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| B1 | Iniciar el recorrido | Abre "Recorrido en curso" con zona, vehículo, ayudantes, insignia "En ruta" y el reloj avanzando | [ ] |
| B2 | Esperar el primer punto | Pasa de "Buscando señal GPS…" a "Registrando ubicación cada 5 segundos…" con coordenadas | [ ] |
| B3 | Moverse (o Play route en el emulador) | La línea del recorrido se dibuja y crece en el mapa | [ ] |
| B4 | Ir atrás, a Programación de hoy | Dice "Recorrido en curso"; VER RECORRIDO EN CURSO vuelve al mapa sin perder la línea | [ ] |
| B5 | Ver Mis programaciones | La de hoy muestra la insignia "En ruta" | [ ] |
| B6 | Bloquear la pantalla 1 a 2 minutos caminando (celular real) | Notificación "Recorrido en curso"; al desbloquear, la línea cubre ese tramo | [ ] |
| B7 | Modo avión (o detener el backend) 1 minuto, luego reconectar | "Sin conexión: N ubicaciones por enviar"; al volver baja a 0 y el tramo aparece | [ ] |
| B8 | Revisar en el sistema web como admin | El recorrido aparece en curso con sus ubicaciones | [ ] |

## 2. Finalizar recorrido (pantallas 6 y 7)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| B9 | Abrir Finalizar | Muestra zona, vehículo, ayudantes, turno y fecha y hora de inicio | [ ] |
| B10 | Finalizar con la observación vacía | "La observación es obligatoria." | [ ] |
| B11 | Observación de 1 o 2 letras | "Escriba al menos 3 caracteres." | [ ] |
| B12 | Pegar un texto muy largo | El contador llega a 500/500 y no deja escribir más | [ ] |
| B13 | Tocar Finalizar y luego Cancelar | Aparece "¿Finalizar recorrido?"; con Cancelar el recorrido sigue | [ ] |
| B14 | Finalizar y confirmar | "Recorrido finalizado" con la hora; se apaga la notificación del GPS y abre el detalle | [ ] |
| B15 | Volver a Programación de hoy | Botón gris "Recorrido completado a las HH:MM"; no se puede iniciar otro | [ ] |

## 3. Historial y detalle (pantallas 8 y 9)

| # | Qué hacer | Qué tiene que pasar | OK |
|---|-----------|---------------------|----|
| B16 | Historial con el conductor sin recorridos | "Todavía no tiene recorridos registrados." | [ ] |
| B17 | Historial con el conductor que finalizó | El recorrido aparece con fecha, horario, zona, vehículo y estado | [ ] |
| B18 | Abrir el detalle | Mapa con inicio (verde) y fin (rojo), horas, ayudantes y la observación de B14 | [ ] |
| B19 | Tocar "Ver recorrido en mapa" | Mapa grande con el número de ubicaciones registradas | [ ] |
| B20 | Iniciar y finalizar enseguida, sin GPS | "Este recorrido no tiene ubicaciones registradas." | [ ] |
| B21 | Comparar con el sistema web | Horas, observación y trayectoria coinciden con lo que ve el admin | [ ] |

---

## 4. Ensayo de la exposición (con A)

A presenta los pasos 1 a 4; B presenta los pasos 5 a 8. Uno maneja el sistema web en la PC y el otro la app.

1. **Sistema web (A):** mostrar la programación de hoy con un ayudante sin asistencia
2. **App (A):** login → Mis programaciones → Programación de hoy, con el botón desactivado
3. **Sistema web (A):** marcar la asistencia que falta
4. **App (A):** recargar → botón activo → "¡Todo el personal ha asistido!"
5. **App (B):** iniciar → mapa dibujando la ruta
6. **App (B):** modo avión y envío de ubicaciones al volver la señal
7. **App (B):** finalizar con observación → detalle con inicio, fin y trayectoria
8. **App y sistema web (B):** historial en la app y el mismo recorrido visto como admin

**Antes de exponer:**

- [ ] Ensayo completo sin errores, al menos 2 veces
- [ ] La demo dura lo que les toca exponer
- [ ] Video grabado de la demo por si falla el Wi-Fi o el emulador
- [ ] Si usan celular real: misma red Wi-Fi que la PC, IP verificada con `ipconfig` y firewall permitido en redes privadas
- [ ] Backend levantado y app abierta **antes** de empezar (la primera compilación tarda varios minutos)

## 5. Registro de errores

| Caso | Qué pasó | Captura / error | Corregido |
|------|----------|-----------------|-----------|
|  |  |  |  |
|  |  |  |  |
|  |  |  |  |
