<?php

namespace App\Models;

use App\Models\Concerns\Auditable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Support\Str;

/** Recorrido que hace el conductor para cumplir una programación (app móvil, Avance 6). */
class Recorrido extends Model
{
    use Auditable;

    public const EN_CURSO = 'en_curso';

    public const COMPLETADO = 'completado';

    public const ESTADOS = [self::EN_CURSO => 'En ruta', self::COMPLETADO => 'Completado'];

    protected $table = 'trips';

    protected $fillable = ['programming_id', 'driver_id', 'status', 'started_at', 'ended_at', 'observation'];

    /** La clave en vivo solo se entrega a quien abre el seguimiento (ServicioEnVivo). */
    protected $hidden = ['live_key'];

    protected static function booted(): void
    {
        static::creating(function (self $recorrido) {
            $recorrido->live_key ??= Str::random(40);
        });
    }

    /** Clave de la foto en vivo; los recorridos anteriores a ella la reciben la primera vez que se pide. */
    public function claveEnVivo(): string
    {
        if (! $this->live_key) {
            // Con whereNull: si dos ciudadanos la piden a la vez, ambos reciben la misma.
            static::whereKey($this->id)->whereNull('live_key')->update(['live_key' => Str::random(40)]);
            $this->live_key = static::whereKey($this->id)->value('live_key');
            $this->syncOriginalAttribute('live_key');
        }

        return $this->live_key;
    }

    protected function casts(): array
    {
        return ['started_at' => 'datetime', 'ended_at' => 'datetime'];
    }

    public function programacion(): BelongsTo
    {
        return $this->belongsTo(Programacion::class, 'programming_id');
    }

    public function conductor(): BelongsTo
    {
        return $this->belongsTo(Personal::class, 'driver_id');
    }

    public function puntos(): HasMany
    {
        return $this->hasMany(PuntoRecorrido::class, 'trip_id')->orderBy('recorded_at')->orderBy('id');
    }

    /** La posición más reciente del vehículo (por la hora en que se tomó: pueden llegar atrasadas si hubo cortes de señal). */
    public function ultimoPunto(): HasOne
    {
        return $this->hasOne(PuntoRecorrido::class, 'trip_id')->ofMany(['recorded_at' => 'max', 'id' => 'max']);
    }

    public function calificaciones(): HasMany
    {
        return $this->hasMany(CalificacionRecorrido::class, 'trip_id');
    }

    public function enCurso(): bool
    {
        return $this->status === self::EN_CURSO;
    }

    public function scopeActivos(Builder $consulta): Builder
    {
        return $consulta->where('status', self::EN_CURSO);
    }
}
