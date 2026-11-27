<?php

namespace Database\Seeders;

use App\Models\Asistencia;
use App\Models\Personal;
use App\Models\Programacion;
use App\Models\Recorrido;
use App\Models\TipoPersonal;
use App\Models\Turno;
use App\Models\Vehiculo;
use App\Models\Zona;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Datos para probar las aplicaciones móviles: deja, para el TURNO QUE ESTÁ EN CURSO, una programación del conductor de ejemplo
 * con la asistencia de todo su personal marcada. Así la app del conductor ya puede «Iniciar recorrido» y la del ciudadano
 * puede seguirlo. Se puede repetir (por ejemplo, para una segunda prueba o al cambiar de turno).
 *
 *   php artisan db:seed --class=EscenarioMovilSeeder
 *
 * Solo funciona en entornos de desarrollo o de demostración (nunca sobre datos reales).
 */
class EscenarioMovilSeeder extends Seeder
{
    public const CONDUCTOR = 'carlos.guerrero@conductor.test';

    public function run(): void
    {
        if (! app()->environment(['local', 'testing']) && ! config('proyecto.sembrar_demo')) {
            $this->command?->error('Solo se puede usar en desarrollo o demostración (APP_ENV=local o SEED_DEMO=true).');

            return;
        }

        $ahora = now();
        $turno = Turno::all()->first(function (Turno $t) use ($ahora) {
            $dia = $t->jornadaPara($ahora);

            return $ahora->gte($t->inicioDe($dia)) && $ahora->lt($t->finDe($dia));
        });

        $conductor = Personal::where('email', self::CONDUCTOR)->first();
        $zona = Zona::where('status', true)->orderBy('id')->first();

        if (! $turno || ! $conductor || ! $zona) {
            $this->command?->error('Faltan datos de ejemplo (turno en curso, conductor o zona). Ejecute primero: php artisan migrate --seed');

            return;
        }

        $dia = $turno->jornadaPara($ahora);

        $programacion = DB::transaction(function () use ($turno, $dia, $conductor, $zona) {
            // Un recorrido que quedó abierto en una prueba anterior impediría iniciar otro: se da por completado.
            Recorrido::activos()->where('driver_id', $conductor->id)->get()->each->update([
                'status' => Recorrido::COMPLETADO, 'ended_at' => now(), 'observation' => 'Cerrado al preparar una nueva prueba.',
            ]);

            $programacion = $this->programacionDelConductor($turno, $dia, $conductor)
                ?? $this->programacionNueva($turno, $dia, $conductor, $zona)
                ?? $this->tomarProgramacionDelTurno($turno, $dia, $conductor);

            if ($programacion) {
                $this->marcarAsistencia($programacion->load(['conductor', 'ayudantes']), $turno, $dia);
            }

            return $programacion;
        });

        if (! $programacion) {
            $this->command?->error('No hay vehículo ni personal libre en este turno. Cree la programación desde el panel (Programación).');

            return;
        }

        $programacion->load(['zona', 'vehiculo']);
        $this->command?->info("Listo: turno {$turno->name} del {$dia}, zona «{$programacion->zona->name}», vehículo {$programacion->vehiculo->plate}.");
        $this->command?->info('App del conductor: '.self::CONDUCTOR.' / secret123');
        $this->command?->info("App del ciudadano: regístrese y elija la zona «{$programacion->zona->name}».");
    }

    /** La que el conductor de ejemplo ya tiene en este turno; si tuvo un recorrido de prueba, se borra para repetirla. */
    private function programacionDelConductor(Turno $turno, string $dia, Personal $conductor): ?Programacion
    {
        $programacion = Programacion::whereDate('date', $dia)->where('shift_id', $turno->id)->where('driver_id', $conductor->id)->first();

        if (! $programacion) {
            return null;
        }

        if ($recorrido = $programacion->recorrido) {
            DB::table('trip_ratings')->where('trip_id', $recorrido->id)->delete();
            DB::table('trip_points')->where('trip_id', $recorrido->id)->delete();
            $recorrido->delete();
            $programacion->unsetRelation('recorrido');
        }

        if (! $programacion->esProgramado()) {
            $programacion->update(['status' => Programacion::PROGRAMADO]);
        }

        return $programacion;
    }

    /** Una programación nueva con un vehículo libre y los ayudantes disponibles que caben en él. */
    private function programacionNueva(Turno $turno, string $dia, Personal $conductor, Zona $zona): ?Programacion
    {
        $vehiculo = Vehiculo::where('status', true)->where('occupant_capacity', '>', 1)
            ->whereNotIn('id', Programacion::whereDate('date', $dia)->where('shift_id', $turno->id)->pluck('vehicle_id'))
            ->orderByDesc('occupant_capacity')->orderBy('id')->first();

        if (! $vehiculo) {
            return null;
        }

        $ocupados = DB::table('programming_helpers')->whereDate('date', $dia)->where('shift_id', $turno->id)->pluck('user_id');
        $ayudantes = Personal::disponibles(Carbon::parse($dia))->where('usertype_id', TipoPersonal::ayudante()->id)
            ->whereNotIn('users.id', $ocupados)->orderBy('users.id')->limit($vehiculo->occupant_capacity - 1)->get();

        if ($ayudantes->isEmpty()) {
            return null;
        }

        $programacion = Programacion::create([
            'date' => $dia, 'zone_id' => $zona->id, 'shift_id' => $turno->id, 'vehicle_id' => $vehiculo->id,
            'driver_id' => $conductor->id, 'status' => Programacion::PROGRAMADO,
        ]);
        $programacion->asignarAyudantes($ayudantes->pluck('id')->all());

        return $programacion;
    }

    /** Si todo está ocupado, el conductor de ejemplo toma una programación pendiente del turno que aún no tiene recorrido. */
    private function tomarProgramacionDelTurno(Turno $turno, string $dia, Personal $conductor): ?Programacion
    {
        $libre = Programacion::with('recorrido')->whereDate('date', $dia)->where('shift_id', $turno->id)->orderBy('id')->get()
            ->first(fn (Programacion $p) => $p->esProgramado() && ! $p->recorrido);

        $libre?->update(['driver_id' => $conductor->id]);

        return $libre;
    }

    /** Entrada «presente» del conductor y de sus ayudantes en este turno. */
    private function marcarAsistencia(Programacion $programacion, Turno $turno, string $dia): void
    {
        foreach ([$programacion->conductor, ...$programacion->ayudantes] as $persona) {
            $marca = Asistencia::where('user_id', $persona->id)->where('schedule_id', $turno->id)->whereDate('shift_date', $dia)
                ->where('type', Asistencia::ENTRADA)->first() ?? new Asistencia;

            $marca->fill([
                'user_id' => $persona->id, 'schedule_id' => $turno->id, 'shift_date' => $dia, 'type' => Asistencia::ENTRADA,
                'date' => $dia, 'time' => $turno->time_start, 'status' => Asistencia::PRESENTE, 'source' => 'admin',
            ])->save();
        }
    }
}
