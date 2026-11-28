<?php

namespace App\Services;

use App\Models\PuntoRecorrido;
use App\Models\Recorrido;
use Illuminate\Support\Facades\Cache;

/**
 * «Foto en vivo» de un recorrido, pensada para miles de ciudadanos mirando a la vez: todos los que siguen el mismo
 * camión piden la misma dirección y reciben la misma respuesta, así que se calcula una vez cada pocos segundos y no una
 * vez por teléfono. Con Docker la reutiliza además nginx (ver docker-compose.yml) y las peticiones ni llegan a PHP.
 *
 * No lleva datos personales: solo el estado y las últimas ubicaciones del vehículo.
 */
class ServicioEnVivo
{
    public function __construct(private readonly ServicioCiudadano $ciudadano) {}

    /** Lo que recibe la app al abrir el seguimiento: dónde consultar y cada cuántos segundos. @return array{ruta: string, cada: int} */
    public function acceso(Recorrido $r): array
    {
        return ['ruta' => '/api/vivo/'.$r->claveEnVivo(), 'cada' => $this->cada()];
    }

    /** La foto vigente del recorrido de esa clave, o null si la clave no existe. */
    public function foto(string $clave): ?array
    {
        // Las claves inexistentes no se guardan (remember descarta null): así, inventar claves no llena el disco.
        return Cache::store(config('proyecto.en_vivo.cache', 'file'))->remember(
            "en-vivo:{$clave}",
            (int) config('proyecto.en_vivo.segundos_cache', 2),
            fn () => $this->calcular($clave),
        );
    }

    /**
     * `puntos` son las últimas ubicaciones. `anterior_id` es la ubicación justo anterior a ellas (0 = vienen todas):
     * si la app tiene como último un punto más antiguo, le faltan algunos y debe pedir el seguimiento completo.
     */
    private function calcular(string $clave): ?array
    {
        $r = Recorrido::where('live_key', $clave)->first();

        if (! $r) {
            return null;
        }

        $base = ['estado' => $r->status, 'cada' => $this->cada(), 'anterior_id' => 0, 'puntos' => []];

        // Terminado: ya no se publican ubicaciones; la app pide el cierre con su sesión.
        if (! $r->enCurso()) {
            return $base;
        }

        $ventana = (int) config('proyecto.en_vivo.puntos', 24);
        $ultimos = PuntoRecorrido::where('trip_id', $r->id)->orderByDesc('id')->limit($ventana + 1)->get(['id', 'latitude', 'longitude', 'recorded_at']);
        $anterior = $ultimos->count() > $ventana ? $ultimos->pop()->id : 0;

        return [
            'anterior_id' => $anterior,
            'puntos' => $ultimos->reverse()->values()->map(fn (PuntoRecorrido $p) => $this->ciudadano->punto($p))->all(),
        ] + $base;
    }

    private function cada(): int
    {
        return (int) config('proyecto.recorridos.segundos_entre_puntos', 5);
    }
}
