<?php

namespace App\Services;

use App\Models\PuntoRecorrido;
use App\Models\Recorrido;
use Illuminate\Database\Eloquent\Collection;

/**
 * Seguimiento de recorridos en el panel web: lee lo mismo que registra la app del conductor y que ve la del ciudadano
 * (tablas `trips` y `trip_points`), así los tres proyectos muestran siempre el mismo recorrido.
 */
class ServicioSeguimiento
{
    public const EN_RUTA = 'en_ruta';

    /** En curso, pero hace rato que no llega ninguna ubicación. */
    public const SIN_SENAL = 'sin_senal';

    /** El turno ya terminó y el conductor no lo finalizó. */
    public const SIN_CERRAR = 'sin_cerrar';

    public const COMPLETADO = 'completado';

    public const ESTADOS = [
        self::EN_RUTA => 'En ruta',
        self::SIN_SENAL => 'Sin señal',
        self::SIN_CERRAR => 'Sin cerrar',
        self::COMPLETADO => 'Finalizado',
    ];

    private const RELACIONES = [
        'conductor', 'ultimoPunto', 'programacion.zona', 'programacion.turno', 'programacion.vehiculo', 'programacion.ayudantes',
    ];

    /**
     * Recorridos de las programaciones de un día. Hoy incluye además los que siguen abiertos de días anteriores
     * (el turno de noche que pasa la medianoche, o uno que nadie finalizó).
     *
     * @return Collection<int, Recorrido>
     */
    public function delDia(string $fecha, ?int $turnoId = null, ?int $zonaId = null): Collection
    {
        $esHoy = $fecha === today()->toDateString();

        return Recorrido::query()
            ->with(self::RELACIONES)
            ->withCount(['puntos', 'calificaciones'])
            ->withAvg('calificaciones', 'rating')
            ->where(function ($consulta) use ($fecha, $esHoy) {
                $consulta->whereHas('programacion', fn ($p) => $p->where('date', $fecha));

                if ($esHoy) {
                    $consulta->orWhere('status', Recorrido::EN_CURSO);
                }
            })
            ->whereHas('programacion', fn ($p) => $p
                ->when($turnoId, fn ($q) => $q->where('shift_id', $turnoId))
                ->when($zonaId, fn ($q) => $q->where('zone_id', $zonaId)))
            ->orderByDesc('started_at')->orderByDesc('id')
            ->get();
    }

    public function cargar(Recorrido $r): Recorrido
    {
        return $r->load(self::RELACIONES)->loadCount(['puntos', 'calificaciones'])->loadAvg('calificaciones', 'rating');
    }

    public function estado(Recorrido $r): string
    {
        if (! $r->enCurso()) {
            return self::COMPLETADO;
        }

        if ($r->programacion->haTerminado()) {
            return self::SIN_CERRAR;
        }

        return $this->segundosSinSenal($r) > (int) config('proyecto.recorridos.segundos_sin_senal', 30) ? self::SIN_SENAL : self::EN_RUTA;
    }

    /** Segundos desde que llegó al servidor la última ubicación (o desde el inicio, si todavía no llega ninguna). */
    private function segundosSinSenal(Recorrido $r): int
    {
        $ultima = $r->ultimoPunto?->created_at ?? $r->started_at;

        return max(0, (int) $ultima->diffInSeconds(now()));
    }

    /** Ficha de un recorrido para la lista y el mapa. */
    public function resumen(Recorrido $r): array
    {
        $p = $r->programacion;
        $punto = $r->ultimoPunto;
        $estado = $this->estado($r);

        return [
            'id' => $r->id,
            'programacion_id' => $p->id,
            'fecha' => $p->date->format('d/m/Y'),
            'zona_id' => $p->zone_id,
            'zona' => $p->zona?->name,
            'turno' => $p->turno?->name,
            'horario' => $p->turno?->rango,
            'vehiculo' => $p->vehiculo?->name,
            'placa' => $p->vehiculo?->plate,
            'conductor' => $r->conductor?->nombre_completo,
            'ayudantes' => $p->ayudantes->map(fn ($a) => $a->nombre_completo)->values()->all(),
            'estado' => $estado,
            'estado_texto' => self::ESTADOS[$estado],
            'inicio' => $r->started_at->format('H:i'),
            'fin' => $r->ended_at?->format('H:i'),
            'duracion' => max(0, (int) $r->started_at->diffInSeconds($r->ended_at ?? now())),
            'sin_senal' => $r->enCurso() ? $this->segundosSinSenal($r) : null,
            'ultima' => $punto ? ['lat' => $punto->latitude, 'lng' => $punto->longitude, 'hora' => $punto->recorded_at->format('H:i:s')] : null,
            'total_puntos' => (int) $r->puntos_count,
            'observacion' => $r->observation,
            'calificaciones' => (int) $r->calificaciones_count,
            'promedio' => $r->calificaciones_count > 0 ? round((float) $r->calificaciones_avg_rating, 1) : null,
        ];
    }

    /**
     * Ubicaciones que el navegador todavía no tiene. Cada punto va compacto: [id, latitud, longitud, momento (epoch)].
     *
     * @param  array<int, int>  $desde  recorrido => id del último punto ya recibido
     * @return array{puntos: array<int, list<array{0: int, 1: float, 2: float, 3: int}>>, incompletos: list<int>}
     */
    public function puntosNuevos(array $desde): array
    {
        $limite = (int) config('proyecto.recorridos.puntos_por_consulta', 3000);
        $puntos = $incompletos = [];

        foreach ($desde as $recorrido => $ultimo) {
            $nuevos = PuntoRecorrido::where('trip_id', $recorrido)->where('id', '>', $ultimo)
                ->orderBy('id')->limit($limite)->get(['id', 'latitude', 'longitude', 'recorded_at']);

            if ($nuevos->isEmpty()) {
                continue;
            }

            $puntos[$recorrido] = $nuevos->map(fn (PuntoRecorrido $x) => [$x->id, $x->latitude, $x->longitude, $x->recorded_at->getTimestamp()])->all();

            if ($nuevos->count() === $limite) {
                $incompletos[] = $recorrido;
            }
        }

        return ['puntos' => $puntos, 'incompletos' => $incompletos];
    }
}
