<?php

namespace Tests\Feature;

use App\Models\CalificacionRecorrido;
use App\Models\Ciudadano;
use App\Models\Personal;
use App\Models\Programacion;
use App\Models\PuntoRecorrido;
use App\Models\Recorrido;
use App\Models\TipoPersonal;
use App\Models\Turno;
use App\Models\User;
use App\Models\Vehiculo;
use App\Models\Zona;
use App\Support\PerfilesDeUsuario;
use Database\Seeders\ColorVehiculoSeeder;
use Database\Seeders\MarcaSeeder;
use Database\Seeders\ModeloSeeder;
use Database\Seeders\TipoPersonalSeeder;
use Database\Seeders\TipoVehiculoSeeder;
use Database\Seeders\TurnoSeeder;
use Database\Seeders\VehiculoSeeder;
use Database\Seeders\ZonaSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/** Seguimiento en vivo del panel: permisos, estados de los recorridos y entrega de ubicaciones. */
class SeguimientoWebTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    private Turno $manana;

    private int $dni = 71000000;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed([TipoPersonalSeeder::class, TurnoSeeder::class, ZonaSeeder::class, MarcaSeeder::class, ModeloSeeder::class,
            TipoVehiculoSeeder::class, ColorVehiculoSeeder::class, VehiculoSeeder::class]);

        $this->travelTo(Carbon::parse('2026-11-10 08:00:00'));

        $this->admin = User::factory()->create();
        $this->manana = Turno::orderBy('time_start')->firstOrFail();
    }

    private function recorrido(int $indice = 0, ?string $fecha = null, string $estado = Recorrido::EN_CURSO): Recorrido
    {
        $this->dni++;
        $conductor = Personal::create([
            'dni' => (string) $this->dni, 'usertype_id' => TipoPersonal::conductor()->id, 'name' => 'Carlos', 'last_name' => "Prueba{$indice}",
            'birthdate' => '1990-01-01', 'email' => "c{$this->dni}@prueba.test", 'address' => 'Av. Principal 123', 'password' => 'secret123',
            'status' => true, 'license' => 'Q'.$this->dni,
        ]);
        $programacion = Programacion::create([
            'date' => $fecha ?? today()->toDateString(), 'zone_id' => Zona::orderBy('id')->skip($indice)->value('id'), 'shift_id' => $this->manana->id,
            'vehicle_id' => Vehiculo::orderBy('id')->skip($indice)->value('id'), 'driver_id' => $conductor->id, 'status' => Programacion::PROGRAMADO,
        ]);

        return Recorrido::create([
            'programming_id' => $programacion->id, 'driver_id' => $conductor->id, 'status' => $estado,
            'started_at' => Carbon::parse($programacion->date->toDateString().' 07:00:00'),
            'ended_at' => $estado === Recorrido::COMPLETADO ? Carbon::parse($programacion->date->toDateString().' 07:45:00') : null,
        ]);
    }

    private function punto(Recorrido $r, int $haceSegundos, float $lat = -6.76): PuntoRecorrido
    {
        $momento = now()->subSeconds($haceSegundos);
        $punto = new PuntoRecorrido(['trip_id' => $r->id, 'latitude' => $lat, 'longitude' => -79.84, 'recorded_at' => $momento]);
        $punto->created_at = $momento;
        $punto->save();

        return $punto;
    }

    private function datos(array $consulta = [], ?User $usuario = null)
    {
        return $this->actingAs($usuario ?? $this->admin)->getJson(route('admin.seguimiento.datos', $consulta));
    }

    private function usuarioDePerfil(string $perfil, array $permisos): User
    {
        $usuario = User::factory()->create(['role' => $perfil]);
        $usuario->permisos()->createMany(array_map(fn (string $p) => ['permission' => $p], $permisos));

        return $usuario;
    }

    public function test_exige_sesion_y_el_permiso_de_seguimiento(): void
    {
        $r = $this->recorrido();
        $rutas = [route('admin.seguimiento.index'), route('admin.seguimiento.datos'), route('admin.seguimiento.show', $r->id)];

        foreach ($rutas as $ruta) {
            $this->getJson($ruta)->assertUnauthorized();
        }

        // Otro permiso cualquiera no basta: las tres rutas están protegidas.
        $sinPermiso = $this->usuarioDePerfil('operador', ['scheduling.view', 'dashboard.view']);
        foreach ($rutas as $ruta) {
            $this->actingAs($sinPermiso)->getJson($ruta)->assertForbidden();
        }

        $conPermiso = $this->usuarioDePerfil('operador', ['tracking.view']);
        $this->actingAs($conPermiso)->get(route('admin.seguimiento.index'))->assertOk()->assertSee('Seguimiento en vivo')->assertSee('mapaSeguimiento');
        $this->datos(usuario: $conPermiso)->assertOk();
        $this->actingAs($conPermiso)->getJson(route('admin.seguimiento.show', $r->id))->assertOk();
    }

    public function test_los_perfiles_que_supervisan_las_rutas_traen_el_permiso(): void
    {
        foreach (['administrador', 'jefe_operaciones', 'planificador', 'encargado_flota', 'consulta'] as $perfil) {
            $this->assertContains('tracking.view', PerfilesDeUsuario::permisos($perfil), $perfil);
        }
        foreach (['encargado_personal', 'asistencia', 'operador'] as $perfil) {
            $this->assertNotContains('tracking.view', PerfilesDeUsuario::permisos($perfil), $perfil);
        }
    }

    public function test_la_migracion_concede_el_permiso_a_las_cuentas_que_ya_existian(): void
    {
        $jefe = $this->usuarioDePerfil('jefe_operaciones', ['scheduling.view']);
        $personal = $this->usuarioDePerfil('encargado_personal', ['employees.view']);
        $migracion = require database_path('migrations/2026_11_28_100001_grant_tracking_permission.php');

        $migracion->up();
        $migracion->up();   // repetirla no duplica nada

        $this->assertSame(1, $jefe->permisos()->where('permission', 'tracking.view')->count());
        $this->assertSame(0, $personal->permisos()->where('permission', 'tracking.view')->count());
    }

    public function test_entrega_el_recorrido_en_ruta_con_sus_puntos_y_luego_solo_los_nuevos(): void
    {
        $r = $this->recorrido();
        $primero = $this->punto($r, 15, -6.7601);
        $segundo = $this->punto($r, 5, -6.7602);

        $respuesta = $this->datos(['con_zonas' => 1])->assertOk()
            ->assertJsonPath('es_hoy', true)
            ->assertJsonPath('kpis', ['total' => 1, 'en_ruta' => 1, 'atencion' => 0, 'finalizados' => 0])
            ->assertJsonPath('recorridos.0.estado', 'en_ruta')
            ->assertJsonPath('recorridos.0.total_puntos', 2)
            ->assertJsonPath('recorridos.0.ultima.lat', -6.7602)
            ->assertJsonPath('recorridos.0.conductor', $r->conductor->nombre_completo);

        $this->assertSame([$primero->id, $segundo->id], array_column($respuesta->json("puntos.{$r->id}"), 0));
        $this->assertNotEmpty($respuesta->json("zonas.{$r->programacion->zone_id}"));

        $tercero = $this->punto($r, 0, -6.7603);
        $nuevos = $this->datos(['desde' => [$r->id => $segundo->id]])->assertOk();

        $this->assertSame([$tercero->id], array_column($nuevos->json("puntos.{$r->id}"), 0));
        $this->assertSame([], $nuevos->json('zonas'));
    }

    public function test_reparte_los_puntos_en_varias_consultas_cuando_son_muchos(): void
    {
        config(['proyecto.recorridos.puntos_por_consulta' => 2]);
        $r = $this->recorrido();
        foreach ([30, 20, 10] as $hace) {
            $this->punto($r, $hace);
        }

        $respuesta = $this->datos()->assertOk()->assertJsonPath('incompletos', [$r->id]);
        $ultimo = array_column($respuesta->json("puntos.{$r->id}"), 0)[1];

        $resto = $this->datos(['desde' => [$r->id => $ultimo]])->assertOk()->assertJsonPath('incompletos', []);
        $this->assertCount(1, $resto->json("puntos.{$r->id}"));
    }

    public function test_distingue_sin_senal_sin_cerrar_y_finalizado(): void
    {
        $sinSenal = $this->recorrido(0);
        $this->punto($sinSenal, 120);
        $finalizado = $this->recorrido(1, estado: Recorrido::COMPLETADO);
        $this->punto($finalizado, 900);
        $olvidado = $this->recorrido(2, today()->subDay()->toDateString());

        $filas = collect($this->datos()->assertOk()
            ->assertJsonPath('kpis', ['total' => 3, 'en_ruta' => 0, 'atencion' => 2, 'finalizados' => 1])
            ->json('recorridos'))->keyBy('id');

        $this->assertSame('sin_senal', $filas[$sinSenal->id]['estado']);
        $this->assertSame(120, $filas[$sinSenal->id]['sin_senal']);
        $this->assertSame('completado', $filas[$finalizado->id]['estado']);
        $this->assertNull($filas[$finalizado->id]['sin_senal']);
        $this->assertSame(2700, $filas[$finalizado->id]['duracion']);
        $this->assertSame('sin_cerrar', $filas[$olvidado->id]['estado']);
    }

    public function test_los_puntos_de_un_finalizado_solo_viajan_si_esta_elegido(): void
    {
        $r = $this->recorrido(estado: Recorrido::COMPLETADO);
        $this->punto($r, 600);

        $this->assertSame([], $this->datos()->assertOk()->json('puntos'));
        $this->assertCount(1, $this->datos(['seleccionado' => $r->id])->assertOk()->json("puntos.{$r->id}"));
    }

    public function test_filtra_por_fecha_turno_y_zona(): void
    {
        $norte = $this->recorrido(0);
        $otro = $this->recorrido(1);
        $pasado = $this->recorrido(2, '2026-11-06', Recorrido::COMPLETADO);

        $this->assertEqualsCanonicalizing([$norte->id, $otro->id], array_column($this->datos()->json('recorridos'), 'id'));
        $this->assertSame([$pasado->id], array_column($this->datos(['fecha' => '2026-11-06'])->assertJsonPath('es_hoy', false)->json('recorridos'), 'id'));
        $this->assertSame([$norte->id], array_column($this->datos(['zona_id' => $norte->programacion->zone_id])->json('recorridos'), 'id'));
        $this->assertSame([], $this->datos(['turno_id' => Turno::where('id', '!=', $this->manana->id)->value('id')])->json('recorridos'));
        $this->datos(['fecha' => '10/11/2026'])->assertUnprocessable();
    }

    public function test_ver_recorrido_abre_su_dia_y_la_ficha_muestra_las_calificaciones_sin_datos_del_ciudadano(): void
    {
        $r = $this->recorrido(0, '2026-11-06', Recorrido::COMPLETADO);
        $ciudadano = Ciudadano::create([
            'dni' => '70000009', 'name' => 'Ana', 'last_name' => 'Vecina', 'email' => 'ana@prueba.test', 'password' => 'secret123',
            'zone_id' => $r->programacion->zone_id, 'status' => true,
        ]);
        CalificacionRecorrido::create(['trip_id' => $r->id, 'citizen_id' => $ciudadano->id, 'rating' => 4, 'comment' => 'Puntual']);

        $this->actingAs($this->admin)->get(route('admin.seguimiento.index', ['recorrido' => $r->id]))->assertOk()
            ->assertSee('value="2026-11-06"', false)->assertSee('data-recorrido="'.$r->id.'"', false);

        $ficha = $this->actingAs($this->admin)->getJson(route('admin.seguimiento.show', $r->id))->assertOk()
            ->assertJsonPath('recorrido.promedio', 4)
            ->assertJsonPath('opiniones.0.estrellas', 4)
            ->assertJsonPath('opiniones.0.comentario', 'Puntual');

        $this->assertStringNotContainsString('ana@prueba.test', $ficha->getContent());
        $this->assertStringNotContainsString('70000009', $ficha->getContent());
        $this->actingAs($this->admin)->getJson(route('admin.seguimiento.show', 999999))->assertNotFound();
    }

    public function test_el_dashboard_y_la_lista_de_programaciones_indican_que_hay_recorrido(): void
    {
        $r = $this->recorrido();
        $ajax = ['X-Requested-With' => 'XMLHttpRequest'];

        $this->actingAs($this->admin)->getJson(route('admin.programaciones.dashboard'), $ajax)->assertOk()
            ->assertJsonPath('programaciones.0.recorrido_id', $r->id);

        $lista = $this->actingAs($this->admin)->getJson(route('admin.programaciones.index', ['inicio' => today()->toDateString(), 'fin' => today()->toDateString()]), $ajax)->assertOk();
        $this->assertStringContainsString('"recorrido_id":'.$r->id, $lista->getContent());
    }
}
