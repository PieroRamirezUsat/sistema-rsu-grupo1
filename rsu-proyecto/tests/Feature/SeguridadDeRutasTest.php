<?php

namespace Tests\Feature;

use App\Models\Ciudadano;
use App\Models\Personal;
use App\Models\TipoPersonal;
use App\Models\User;
use App\Models\Zona;
use App\Support\CatalogoPermisos;
use Database\Seeders\TipoPersonalSeeder;
use Database\Seeders\ZonaSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Route as Ruta;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

/**
 * Recorre TODAS las rutas registradas: una pantalla o un servicio nuevo que quede sin proteger hace fallar estas pruebas,
 * aunque nadie haya escrito una prueba específica para él.
 */
class SeguridadDeRutasTest extends TestCase
{
    use RefreshDatabase;

    /** Pantallas del panel que cualquier usuario con sesión puede abrir. */
    private const PANEL_SIN_PERMISO = ['admin.inicio', 'admin.asistencias.marcacion.estado'];

    /** Servicios de la API que a propósito no piden sesión. */
    private const API_PUBLICA = [
        'api/health', 'api/vivo/{clave}', 'api/conductor/login', 'api/ciudadano/login', 'api/ciudadano/registro',
        'api/ciudadano/zonas', 'api/ciudadano/zonas/ubicacion',
    ];

    /** @return Collection<int, array{Ruta, string, string}> ruta, método y dirección con parámetros de relleno */
    private function rutas(string $prefijo): Collection
    {
        return collect(Route::getRoutes()->getRoutes())
            ->filter(fn (Ruta $r) => $r->uri() === $prefijo || str_starts_with($r->uri(), "{$prefijo}/"))
            ->flatMap(fn (Ruta $r) => collect($r->methods())->reject(fn ($m) => in_array($m, ['HEAD', 'OPTIONS'], true))
                ->map(fn (string $m) => [$r, $m, '/'.preg_replace('/\{[^}]+\}/', '999999', $r->uri())]));
    }

    public function test_cada_ruta_del_panel_tiene_un_permiso_asignado(): void
    {
        $sinProteger = $this->rutas('admin')
            ->map(fn (array $x) => $x[0])
            ->reject(fn (Ruta $r) => in_array($r->getName(), self::PANEL_SIN_PERMISO, true))
            ->filter(fn (Ruta $r) => CatalogoPermisos::paraRuta($r->getName()) === null)
            ->map(fn (Ruta $r) => $r->uri().' ('.($r->getName() ?? 'sin nombre').')')
            ->unique()->values()->all();

        $this->assertSame([], $sinProteger, 'Rutas del panel que cualquiera con sesión podría usar.');
    }

    public function test_sin_sesion_no_se_entra_a_ninguna_ruta_del_panel(): void
    {
        $rutas = $this->rutas('admin');
        $this->assertGreaterThan(100, $rutas->count());

        foreach ($rutas as [$ruta, $metodo, $url]) {
            $estado = $this->json($metodo, $url)->getStatusCode();

            $this->assertContains($estado, [401, 404], "{$metodo} {$ruta->uri()} respondió {$estado} sin sesión.");
        }
    }

    public function test_un_usuario_sin_permisos_no_puede_usar_ninguna_ruta_del_panel(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'operador']));

        foreach ($this->rutas('admin') as [$ruta, $metodo, $url]) {
            if (in_array($ruta->getName(), self::PANEL_SIN_PERMISO, true)) {
                continue;
            }

            $estado = $this->json($metodo, $url)->getStatusCode();

            // 404: el registro pedido no existe y se rechaza antes de mirar el permiso; en ningún caso hay datos.
            $this->assertContains($estado, [403, 404], "{$metodo} {$ruta->uri()} respondió {$estado} a un usuario sin permisos.");
        }
    }

    public function test_la_api_exige_un_token_salvo_en_los_servicios_publicos(): void
    {
        foreach ($this->rutas('api') as [$ruta, $metodo, $url]) {
            if (in_array($ruta->uri(), self::API_PUBLICA, true)) {
                continue;
            }
            $this->app['auth']->forgetGuards();

            $estado = $this->json($metodo, $url)->getStatusCode();

            $this->assertContains($estado, [401, 404], "{$metodo} {$ruta->uri()} respondió {$estado} sin token.");
        }
    }

    public function test_los_tokens_de_conductor_y_ciudadano_no_sirven_en_la_otra_api(): void
    {
        $this->seed([TipoPersonalSeeder::class, ZonaSeeder::class]);
        $conductor = Personal::create([
            'dni' => '72000055', 'usertype_id' => TipoPersonal::conductor()->id, 'name' => 'Carlos', 'last_name' => 'Prueba',
            'birthdate' => '1990-01-01', 'email' => 'conductor@prueba.test', 'address' => 'Av. Principal 123', 'password' => 'secret123',
            'status' => true, 'license' => 'Q72000055',
        ]);
        $ciudadano = Ciudadano::create(['dni' => '70000055', 'name' => 'Ana', 'last_name' => 'Vecina', 'email' => 'ana@prueba.test',
            'password' => 'secret123', 'zone_id' => Zona::value('id'), 'status' => true]);
        // El token del conductor se emite sobre su cuenta de usuario, igual que en el inicio de sesión de la app.
        $delConductor = User::findOrFail($conductor->id)->createToken('p', ['conductor'])->plainTextToken;
        $tokens = [
            'api/conductor' => $ciudadano->createToken('p', ['ciudadano'])->plainTextToken,
            'api/ciudadano' => $delConductor,
        ];

        foreach ($tokens as $prefijo => $tokenAjeno) {
            foreach ($this->rutas($prefijo) as [$ruta, $metodo, $url]) {
                if (in_array($ruta->uri(), self::API_PUBLICA, true)) {
                    continue;
                }
                $this->app['auth']->forgetGuards();

                $estado = $this->withToken($tokenAjeno)->json($metodo, $url)->getStatusCode();

                $this->assertContains($estado, [401, 403, 404], "{$metodo} {$ruta->uri()} aceptó un token ajeno ({$estado}).");
            }
        }

        // Y ningún token de las aplicaciones abre el panel web.
        foreach ([$delConductor, $tokens['api/conductor']] as $token) {
            foreach ($this->rutas('admin') as [$ruta, $metodo, $url]) {
                $this->app['auth']->forgetGuards();

                $estado = $this->withToken($token)->json($metodo, $url)->getStatusCode();

                $this->assertContains($estado, [401, 403, 404], "{$metodo} {$ruta->uri()} aceptó un token de aplicación ({$estado}).");
            }
        }
    }
}
