<?php

namespace App\Providers;

use App\Actions\Fortify\CreateNewUser;
use App\Actions\Fortify\ResetUserPassword;
use App\Actions\Fortify\UpdateUserPassword;
use App\Actions\Fortify\UpdateUserProfileInformation;
use App\Http\Responses\RespuestaUniformeDeRecuperacion;
use App\Models\User;
use App\Support\HashFicticio;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;
use Laravel\Fortify\Actions\RedirectIfTwoFactorAuthenticatable;
use Laravel\Fortify\Contracts\FailedPasswordResetLinkRequestResponse;
use Laravel\Fortify\Fortify;

class FortifyServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->bind(
            FailedPasswordResetLinkRequestResponse::class,
            fn ($app, array $parametros) => new RespuestaUniformeDeRecuperacion($parametros['status']),
        );
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        Fortify::createUsersUsing(CreateNewUser::class);
        Fortify::updateUserProfileInformationUsing(UpdateUserProfileInformation::class);
        Fortify::updateUserPasswordsUsing(UpdateUserPassword::class);
        Fortify::resetUserPasswordsUsing(ResetUserPassword::class);
        Fortify::redirectUserForTwoFactorAuthenticationUsing(RedirectIfTwoFactorAuthenticatable::class);

        // El personal (conductores/ayudantes) comparte la tabla users, pero solo marca asistencia: no inicia sesión.
        Fortify::authenticateUsing(function (Request $request) {
            $user = User::where('email', $request->input(Fortify::username()))->whereNull('usertype_id')->first();

            if (! $user) {
                HashFicticio::verificar((string) $request->input('password'));

                return null;
            }

            return Hash::check($request->input('password'), $user->password) && $user->status ? $user : null;
        });

        // Intentos de ingreso: por dirección y, además, por cuenta. La dirección sola no basta, porque detrás de un proxy
        // (Docker) quien se conecta puede inventarla y seguir probando contraseñas.
        RateLimiter::for('login', function (Request $request) {
            $cuenta = $this->cuenta($request->texto(Fortify::username()));

            return [
                Limit::perMinute(5)->by("{$cuenta}|{$request->ip()}"),
                Limit::perMinute(10)->by("cuenta|{$cuenta}"),
            ];
        });

        // Lo mismo para las dos apps móviles; cada una cuenta sus intentos por separado.
        RateLimiter::for('ingreso-app', function (Request $request) {
            $app = $request->is('api/conductor/*') ? 'conductor' : 'ciudadano';

            return [
                Limit::perMinute(6)->by("{$app}|ip|{$request->ip()}"),
                Limit::perMinute(10)->by("{$app}|cuenta|{$this->cuenta($request->texto('email'))}"),
            ];
        });

        RateLimiter::for('two-factor', function (Request $request) {
            return Limit::perMinute(5)->by($request->session()->get('login.id'));
        });

        RateLimiter::for('passkeys', function (Request $request) {
            $credentialId = $request->input('credential.id');

            return Limit::perMinute(10)->by(
                ($credentialId ?: $request->session()->getId()).'|'.$request->ip()
            );
        });
    }

    /** El correo escrito de una sola forma (la base de datos no distingue mayúsculas ni tildes). */
    private function cuenta(string $correo): string
    {
        return Str::transliterate(Str::lower(trim($correo)));
    }
}
