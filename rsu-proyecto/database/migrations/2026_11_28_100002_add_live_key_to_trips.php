<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Seguimiento para miles de ciudadanos:
     * - `trips.live_key`: clave difícil de adivinar con la que se consulta la «foto en vivo» sin iniciar sesión en cada petición.
     *   Los recorridos anteriores la reciben cuando alguien abre su seguimiento.
     * - índice (trip_id, id): la foto lee solo las últimas ubicaciones de un recorrido.
     */
    public function up(): void
    {
        Schema::table('trips', function (Blueprint $tabla) {
            $tabla->string('live_key', 40)->nullable()->unique()->after('driver_id');
        });

        Schema::table('trip_points', function (Blueprint $tabla) {
            $tabla->index(['trip_id', 'id']);
        });
    }

    public function down(): void
    {
        Schema::table('trip_points', function (Blueprint $tabla) {
            $tabla->dropIndex(['trip_id', 'id']);
        });

        Schema::table('trips', function (Blueprint $tabla) {
            $tabla->dropUnique(['live_key']);
            $tabla->dropColumn('live_key');
        });
    }
};
