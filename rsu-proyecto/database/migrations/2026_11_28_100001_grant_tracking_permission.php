<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * «Seguimiento en vivo» estrena el permiso `tracking.view`. Los permisos de un perfil se copian al usuario al asignarlo,
     * así que se concede aquí a las cuentas que ya existían con un perfil que ahora lo incluye. El administrador no lo necesita.
     */
    private const PERFILES = ['jefe_operaciones', 'planificador', 'encargado_flota', 'consulta'];

    public function up(): void
    {
        $filas = DB::table('users')->whereNull('usertype_id')->whereIn('role', self::PERFILES)->pluck('id')
            ->map(fn ($id) => ['user_id' => $id, 'permission' => 'tracking.view', 'created_at' => now(), 'updated_at' => now()])
            ->all();

        DB::table('user_permissions')->insertOrIgnore($filas);
    }

    public function down(): void
    {
        DB::table('user_permissions')->where('permission', 'tracking.view')->delete();
    }
};
