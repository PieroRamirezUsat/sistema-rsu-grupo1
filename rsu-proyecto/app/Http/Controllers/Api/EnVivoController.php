<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\ServicioEnVivo;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;

/**
 * GET /api/vivo/{clave}: la foto en vivo de un recorrido. Sin sesión, cookies ni límite por usuario a propósito, para que
 * cueste casi nada y un proxy pueda repartir la misma respuesta. La clave la entrega el seguimiento (con sesión).
 */
class EnVivoController extends Controller
{
    public function __invoke(Request $request, ServicioEnVivo $enVivo, string $clave): JsonResponse
    {
        $foto = $enVivo->foto($clave);

        if ($foto === null) {
            // Solo se limitan los intentos fallidos (probar claves al azar): quien tiene una clave válida nunca se frena,
            // aunque miles de teléfonos compartan la misma red.
            $intentos = 'en-vivo-fallida:'.$request->ip();
            if (RateLimiter::tooManyAttempts($intentos, (int) config('proyecto.en_vivo.fallidos_por_minuto', 60))) {
                return response()->json(['message' => 'Demasiados intentos. Espere un minuto.'], 429);
            }
            RateLimiter::hit($intentos, 60);

            return response()->json(['message' => 'No se encontró el recorrido.'], 404);
        }

        return response()->json($foto)->header('Cache-Control', 'public, max-age='.(int) config('proyecto.en_vivo.segundos_cache', 2));
    }
}
