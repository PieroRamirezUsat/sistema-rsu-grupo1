<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Detrás de Docker, quien se conecta puede inventar la dirección IP que dice tener (cabecera X-Forwarded-For). Por eso
 * los intentos de ingreso se limitan además por cuenta: cambiar de dirección no permite seguir probando contraseñas.
 */
class LimiteDeIngresoTest extends TestCase
{
    use RefreshDatabase;

    /** Doce intentos contra la misma cuenta, cada uno diciendo venir de una dirección distinta. */
    private function intentos(string $ruta): array
    {
        $estados = [];
        for ($i = 1; $i <= 12; $i++) {
            $estados[] = $this->withServerVariables(['REMOTE_ADDR' => '172.18.0.1'])
                ->withHeader('X-Forwarded-For', "200.48.1.{$i}")
                ->postJson($ruta, ['email' => 'victima@rsu.test', 'password' => "intento-{$i}"])
                ->status();
        }

        return $estados;
    }

    public function test_el_ingreso_del_conductor_se_bloquea_aunque_cambie_de_direccion(): void
    {
        $this->assertContains(429, $this->intentos('/api/conductor/login'));
    }

    public function test_el_ingreso_del_ciudadano_se_bloquea_aunque_cambie_de_direccion(): void
    {
        $this->assertContains(429, $this->intentos('/api/ciudadano/login'));
    }

    public function test_el_ingreso_a_la_web_se_bloquea_aunque_cambie_de_direccion(): void
    {
        $this->assertContains(429, $this->intentos('/login'));
    }

    public function test_el_limite_de_una_cuenta_no_frena_a_las_demas(): void
    {
        $this->intentos('/api/ciudadano/login');

        $this->postJson('/api/ciudadano/login', ['email' => 'otra@rsu.test', 'password' => 'x'])->assertStatus(422);
        $this->postJson('/api/conductor/login', ['email' => 'victima@rsu.test', 'password' => 'x'])->assertStatus(422);
    }
}
