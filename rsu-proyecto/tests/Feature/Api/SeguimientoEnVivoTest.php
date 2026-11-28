<?php

namespace Tests\Feature\Api;

use App\Models\Bitacora;
use App\Models\Ciudadano;
use App\Models\Personal;
use App\Models\Programacion;
use App\Models\PuntoRecorrido;
use App\Models\Recorrido;
use App\Models\TipoPersonal;
use App\Models\Turno;
use App\Models\Vehiculo;
use App\Models\Zona;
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
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/** Foto en vivo (GET /api/vivo/{clave}): la consulta ligera con la que miles de ciudadanos siguen un camión. */
class SeguimientoEnVivoTest extends TestCase
{
    use RefreshDatabase;

    private Recorrido $recorrido;

    protected function setUp(): void
    {
        parent::setUp();

        $this->seed([TipoPersonalSeeder::class, TurnoSeeder::class, ZonaSeeder::class, MarcaSeeder::class, ModeloSeeder::class,
            TipoVehiculoSeeder::class, ColorVehiculoSeeder::class, VehiculoSeeder::class]);
        config(['proyecto.en_vivo.cache' => 'array']);
        Cache::store('array')->clear();
        $this->travelTo(Carbon::parse('2026-11-10 07:00:00'));

        $conductor = Personal::create([
            'dni' => '72000009', 'usertype_id' => TipoPersonal::conductor()->id, 'name' => 'Carlos', 'last_name' => 'Prueba',
            'birthdate' => '1990-01-01', 'email' => 'conductor@prueba.test', 'address' => 'Av. Principal 123', 'password' => 'secret123',
            'status' => true, 'license' => 'Q72000009',
        ]);
        $programacion = Programacion::create([
            'date' => today()->toDateString(), 'zone_id' => Zona::orderBy('id')->value('id'), 'shift_id' => Turno::orderBy('time_start')->value('id'),
            'vehicle_id' => Vehiculo::orderBy('id')->value('id'), 'driver_id' => $conductor->id, 'status' => Programacion::PROGRAMADO,
        ]);
        $this->recorrido = Recorrido::create(['programming_id' => $programacion->id, 'driver_id' => $conductor->id, 'status' => Recorrido::EN_CURSO, 'started_at' => now()]);
    }

    /** @return list<int> */
    private function puntos(int $cuantos): array
    {
        return collect(range(1, $cuantos))->map(fn (int $i) => PuntoRecorrido::create([
            'trip_id' => $this->recorrido->id, 'latitude' => -6.76 - $i / 100000, 'longitude' => -79.84, 'recorded_at' => now()->addSeconds($i),
        ])->id)->all();
    }

    private function url(?string $clave = null): string
    {
        return '/api/vivo/'.($clave ?? $this->recorrido->claveEnVivo());
    }

    public function test_cada_recorrido_nace_con_una_clave_que_no_queda_en_la_bitacora(): void
    {
        $this->assertMatchesRegularExpression('/^[A-Za-z0-9]{40}$/', $this->recorrido->live_key);
        $this->assertArrayNotHasKey('live_key', $this->recorrido->toArray());
        $this->assertStringNotContainsString($this->recorrido->live_key, Bitacora::get()->toJson());
    }

    public function test_un_recorrido_anterior_recibe_su_clave_la_primera_vez(): void
    {
        DB::table('trips')->where('id', $this->recorrido->id)->update(['live_key' => null]);
        $r = Recorrido::findOrFail($this->recorrido->id);
        $otraCopia = Recorrido::findOrFail($this->recorrido->id);

        $clave = $r->claveEnVivo();

        $this->assertSame(40, strlen($clave));
        $this->assertSame($clave, $otraCopia->claveEnVivo());
    }

    public function test_entrega_las_ultimas_ubicaciones_sin_sesion_y_sin_datos_personales(): void
    {
        $ids = $this->puntos(30);

        $respuesta = $this->getJson($this->url())->assertOk()
            ->assertJsonPath('estado', 'en_curso')
            ->assertJsonPath('cada', 5)
            ->assertJsonPath('anterior_id', $ids[5])
            ->assertCookieMissing(config('session.cookie'));

        $this->assertSame(array_slice($ids, 6), array_column($respuesta->json('puntos'), 'id'));
        $this->assertSame(['id', 'lat', 'lng', 'momento'], array_keys($respuesta->json('puntos.0')));
        $this->assertSame(['anterior_id', 'puntos', 'estado', 'cada'], array_keys($respuesta->json()));
        $this->assertStringContainsString('public', $respuesta->headers->get('Cache-Control'));
    }

    public function test_con_pocas_ubicaciones_vienen_todas(): void
    {
        $ids = $this->puntos(3);

        $this->getJson($this->url())->assertOk()->assertJsonPath('anterior_id', 0)->assertJsonPath('puntos.0.id', $ids[0])->assertJsonCount(3, 'puntos');
    }

    public function test_reutiliza_la_foto_y_no_vuelve_a_consultar_la_base(): void
    {
        $this->puntos(3);
        $url = $this->url();
        $this->getJson($url)->assertOk();

        DB::enableQueryLog();
        for ($i = 0; $i < 20; $i++) {
            $this->getJson($url)->assertOk()->assertJsonCount(3, 'puntos');
        }

        $this->assertSame([], DB::getQueryLog());
    }

    public function test_la_foto_se_renueva_al_vencer(): void
    {
        $this->puntos(2);
        $this->getJson($this->url())->assertJsonCount(2, 'puntos');
        $this->puntos(1);

        $this->travel(3)->seconds();

        $this->getJson($this->url())->assertJsonCount(3, 'puntos');
    }

    public function test_al_terminar_ya_no_publica_ubicaciones(): void
    {
        $this->puntos(4);
        $this->recorrido->update(['status' => Recorrido::COMPLETADO, 'ended_at' => now()]);

        $this->getJson($this->url())->assertOk()->assertJsonPath('estado', 'completado')->assertJsonPath('puntos', []);
    }

    public function test_una_clave_inexistente_o_mal_formada_no_encuentra_nada(): void
    {
        $this->getJson($this->url(str_repeat('a', 40)))->assertNotFound();
        $this->getJson($this->url('corta'))->assertNotFound();
        $this->getJson('/api/vivo/'.$this->recorrido->id)->assertNotFound();
    }

    public function test_las_claves_inventadas_no_se_guardan_y_se_limitan_sin_frenar_a_las_validas(): void
    {
        config(['proyecto.en_vivo.fallidos_por_minuto' => 3]);
        $this->puntos(1);

        foreach (['a', 'b', 'c'] as $letra) {
            $this->getJson($this->url(str_repeat($letra, 40)))->assertNotFound();
            $this->assertFalse(Cache::store('array')->has('en-vivo:'.str_repeat($letra, 40)));
        }
        $this->getJson($this->url(str_repeat('d', 40)))->assertStatus(429);

        // Misma IP, clave verdadera: sigue funcionando.
        for ($i = 0; $i < 10; $i++) {
            $this->getJson($this->url())->assertOk();
        }
    }

    public function test_el_seguimiento_con_sesion_entrega_la_direccion_solo_mientras_esta_en_ruta(): void
    {
        $zona = $this->recorrido->programacion->zone_id;
        $ciudadano = Ciudadano::create(['dni' => '70000011', 'name' => 'Ana', 'last_name' => 'Vecina', 'email' => 'ana@prueba.test',
            'password' => 'secret123', 'zone_id' => $zona, 'status' => true]);
        $token = $ciudadano->createToken('prueba', ['ciudadano'])->plainTextToken;
        $url = "/api/ciudadano/programaciones/{$this->recorrido->programming_id}/seguimiento";

        $this->withToken($token)->getJson($url)->assertOk()
            ->assertJsonPath('en_vivo.ruta', '/api/vivo/'.$this->recorrido->live_key)
            ->assertJsonPath('en_vivo.cada', 5);

        $this->recorrido->update(['status' => Recorrido::COMPLETADO, 'ended_at' => now()]);
        $this->app['auth']->forgetGuards();

        $this->withToken($token)->getJson($url)->assertOk()->assertJsonPath('en_vivo', null);
    }
}
