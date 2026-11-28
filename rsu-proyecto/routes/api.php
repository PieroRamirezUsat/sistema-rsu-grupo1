<?php

use App\Http\Controllers\Api\Ciudadano\AccesoController as AccesoCiudadano;
use App\Http\Controllers\Api\Ciudadano\ProgramacionController as ProgramacionCiudadano;
use App\Http\Controllers\Api\Ciudadano\RecorridoController as RecorridoCiudadano;
use App\Http\Controllers\Api\Ciudadano\ZonaController as ZonaCiudadano;
use App\Http\Controllers\Api\Conductor\AccesoController;
use App\Http\Controllers\Api\Conductor\ProgramacionController;
use App\Http\Controllers\Api\Conductor\RecorridoController;
use App\Http\Controllers\Api\EnVivoController;
use App\Http\Controllers\Api\HealthController;
use Illuminate\Support\Facades\Route;

Route::get('/health', HealthController::class);

// Foto en vivo de un recorrido para miles de ciudadanos: sin sesión (la clave es difícil de adivinar) y reutilizable por nginx.
Route::get('vivo/{clave}', EnVivoController::class)->where('clave', '[A-Za-z0-9]{40}')->name('api.vivo');

/*
| API de la app móvil del conductor (Avance 6). Todas las rutas quedan bajo /api/conductor.
| Autenticación: token de Sanctum en la cabecera «Authorization: Bearer <token>».
*/

Route::prefix('conductor')->name('api.conductor.')->group(function () {
    // Cada límite lleva su propio nombre (tercer parámetro): sin él, Laravel cuenta juntas todas las rutas de una misma IP.
    Route::post('login', [AccesoController::class, 'login'])->middleware('throttle:ingreso-app')->name('login');

    Route::middleware(['auth:sanctum', 'conductor', 'throttle:120,1,conductor-api'])->group(function () {
        Route::get('perfil', [AccesoController::class, 'perfil'])->name('perfil');
        Route::post('logout', [AccesoController::class, 'logout'])->name('logout');

        Route::get('programaciones', [ProgramacionController::class, 'index'])->name('programaciones.index');
        Route::get('programaciones/hoy', [ProgramacionController::class, 'hoy'])->name('programaciones.hoy');
        Route::get('programaciones/{programacion}', [ProgramacionController::class, 'show'])->whereNumber('programacion')->name('programaciones.show');

        Route::post('programaciones/{programacion}/recorrido', [RecorridoController::class, 'iniciar'])->whereNumber('programacion')->name('recorridos.iniciar');
        Route::get('recorridos', [RecorridoController::class, 'index'])->name('recorridos.index');
        Route::get('recorridos/actual', [RecorridoController::class, 'actual'])->name('recorridos.actual');
        Route::get('recorridos/{recorrido}', [RecorridoController::class, 'show'])->whereNumber('recorrido')->name('recorridos.show');
        Route::post('recorridos/{recorrido}/finalizar', [RecorridoController::class, 'finalizar'])->whereNumber('recorrido')->name('recorridos.finalizar');
    });

    // El GPS manda un punto cada 5 s (o un lote si estuvo sin señal): límite propio por minuto.
    Route::middleware(['auth:sanctum', 'conductor', 'throttle:60,1,conductor-gps'])
        ->post('recorridos/{recorrido}/puntos', [RecorridoController::class, 'puntos'])->whereNumber('recorrido')->name('recorridos.puntos');
});

/*
| API de la app móvil del ciudadano (Avance 7). Todas las rutas quedan bajo /api/ciudadano.
| El token del ciudadano (habilidad «ciudadano») no sirve en la API del conductor ni al revés.
*/

Route::prefix('ciudadano')->name('api.ciudadano.')->group(function () {
    Route::post('registro', [AccesoCiudadano::class, 'registro'])->middleware('throttle:10,1,ciudadano-registro')->name('registro');
    Route::post('login', [AccesoCiudadano::class, 'login'])->middleware('throttle:ingreso-app')->name('login');

    // Públicas: se usan al registrarse, cuando todavía no hay sesión.
    Route::middleware('throttle:60,1,ciudadano-zonas')->group(function () {
        Route::get('zonas', [ZonaCiudadano::class, 'index'])->name('zonas.index');
        Route::get('zonas/ubicacion', [ZonaCiudadano::class, 'ubicacion'])->name('zonas.ubicacion');
    });

    Route::middleware(['auth:sanctum', 'ciudadano', 'throttle:120,1,ciudadano-api'])->group(function () {
        Route::get('perfil', [AccesoCiudadano::class, 'perfil'])->name('perfil');
        Route::put('perfil/zona', [AccesoCiudadano::class, 'cambiarZona'])->name('perfil.zona');
        Route::post('logout', [AccesoCiudadano::class, 'logout'])->name('logout');

        Route::get('programaciones', [ProgramacionCiudadano::class, 'index'])->name('programaciones.index');
        Route::get('programaciones/{programacion}', [ProgramacionCiudadano::class, 'show'])->whereNumber('programacion')->name('programaciones.show');
        Route::get('programaciones/{programacion}/seguimiento', [ProgramacionCiudadano::class, 'seguimiento'])->whereNumber('programacion')->name('programaciones.seguimiento');

        Route::get('recorridos', [RecorridoCiudadano::class, 'index'])->name('recorridos.index');
        Route::get('recorridos/{recorrido}', [RecorridoCiudadano::class, 'show'])->whereNumber('recorrido')->name('recorridos.show');
        Route::post('recorridos/{recorrido}/calificacion', [RecorridoCiudadano::class, 'calificar'])->whereNumber('recorrido')->name('recorridos.calificar');
    });
});
