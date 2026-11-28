<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\CalificacionRecorrido;
use App\Models\Recorrido;
use App\Models\Turno;
use App\Models\Zona;
use App\Services\ServicioSeguimiento;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Seguimiento en vivo: el panel muestra en un mapa los recorridos que registra la app del conductor.
 * Es de solo consulta; el recorrido se inicia y se finaliza únicamente desde la app.
 */
class SeguimientoController extends Controller
{
    public function __construct(private readonly ServicioSeguimiento $seguimiento) {}

    /** Pantalla. Con `?recorrido=ID` (botón «Ver recorrido») abre el día de ese recorrido y lo deja elegido. */
    public function index(Request $request)
    {
        $pedido = $request->integer('recorrido');
        $recorrido = $pedido > 0 ? Recorrido::with('programacion')->find($pedido) : null;

        return view('admin.seguimiento.index', [
            'fecha' => $recorrido?->programacion->date->toDateString() ?? today()->toDateString(),
            'hoy' => today()->toDateString(),
            'recorrido' => $recorrido?->id,
            'segundos' => (int) config('proyecto.recorridos.segundos_entre_puntos', 5),
            'turnos' => Turno::orderBy('time_start')->get(['id', 'name']),
            'zonas' => Zona::orderBy('name')->get(['id', 'name']),
        ]);
    }

    /**
     * Todos los recorridos del día en una sola respuesta. El navegador la pide cada pocos segundos indicando
     * en `desde[recorrido]` el último punto que ya tiene, así solo viajan las ubicaciones nuevas.
     * Se envían los puntos de los recorridos en curso y del que esté elegido.
     */
    public function datos(Request $request): JsonResponse
    {
        $datos = $request->validate([
            'fecha' => ['nullable', 'date_format:Y-m-d'],
            'turno_id' => ['nullable', 'integer'],
            'zona_id' => ['nullable', 'integer'],
            'seleccionado' => ['nullable', 'integer'],
            'desde' => ['nullable', 'array'],
            'desde.*' => ['integer', 'min:0'],
            'con_zonas' => ['nullable', 'boolean'],
        ], ['fecha.date_format' => 'La fecha no es válida.']);

        $fecha = $datos['fecha'] ?? today()->toDateString();
        $recorridos = $this->seguimiento->delDia($fecha, $this->entero($datos, 'turno_id'), $this->entero($datos, 'zona_id'));
        $elegido = $this->entero($datos, 'seleccionado');

        $pedir = [];
        foreach ($recorridos as $r) {
            if ($r->enCurso() || $r->id === $elegido) {
                $pedir[$r->id] = (int) ($datos['desde'][$r->id] ?? 0);
            }
        }

        $filas = $recorridos->map(fn (Recorrido $r) => $this->seguimiento->resumen($r))->values();
        ['puntos' => $puntos, 'incompletos' => $incompletos] = $this->seguimiento->puntosNuevos($pedir);

        $zonas = [];
        if ($request->boolean('con_zonas')) {
            Zona::with('coordenadas')->whereIn('id', $filas->pluck('zona_id')->unique())->get()
                ->each(function (Zona $z) use (&$zonas) {
                    $zonas[$z->id] = $z->vertices();
                });
        }

        return response()->json([
            'ahora' => now()->format('H:i:s'),
            'fecha' => $fecha,
            'es_hoy' => $fecha === today()->toDateString(),
            'kpis' => [
                'total' => $filas->count(),
                'en_ruta' => $filas->where('estado', ServicioSeguimiento::EN_RUTA)->count(),
                'atencion' => $filas->whereIn('estado', [ServicioSeguimiento::SIN_SENAL, ServicioSeguimiento::SIN_CERRAR])->count(),
                'finalizados' => $filas->where('estado', ServicioSeguimiento::COMPLETADO)->count(),
            ],
            'recorridos' => $filas,
            'puntos' => (object) $puntos,
            'incompletos' => $incompletos,
            'zonas' => (object) $zonas,
        ]);
    }

    /** Ficha de un recorrido con las calificaciones que dejaron los ciudadanos (sin sus datos personales). */
    public function show(int $recorrido): JsonResponse
    {
        $r = $this->seguimiento->cargar(Recorrido::findOrFail($recorrido));

        return response()->json([
            'recorrido' => $this->seguimiento->resumen($r),
            'opiniones' => $r->calificaciones()->latest()->limit(50)->get()->map(fn (CalificacionRecorrido $c) => [
                'estrellas' => $c->rating,
                'comentario' => $c->comment,
                'fecha' => $c->created_at->format('d/m/Y H:i'),
            ]),
        ]);
    }

    private function entero(array $datos, string $campo): ?int
    {
        return filled($datos[$campo] ?? null) ? (int) $datos[$campo] : null;
    }
}
