#!/usr/bin/env python3
"""Verifica los tres proyectos antes de publicar. Desde la carpeta del repositorio:

    python verificar.py              todo: repositorio, web, las dos apps, seguridad e integración con Docker
    python verificar.py --rapido     sin Docker (no hay integración ni análisis de seguridad externo)
    python verificar.py --carga 1000 además, prueba de carga con esa cantidad de ciudadanos
    python verificar.py --apk        además, compila los dos instaladores

Necesita Python 3.9+, Git, PHP 8.2 con las dependencias instaladas (composer install), Node, Flutter y Docker en
ejecución. Lo que falte se informa como OMITIDO y el resultado final deja de ser «APROBADO».
La integración usa su propio proyecto de Docker («rsu-verificacion», puerto 8095) y lo borra al terminar.
"""
import argparse
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
sys.dont_write_bytecode = True   # sin carpetas __pycache__ en el repositorio
RAIZ = Path(__file__).resolve().parent
WEB = RAIZ / 'rsu-proyecto'
APPS = ('RSUMobile', 'RSUClientMobile')
PUERTO = 8095
resultados = []


class Omitido(Exception):
    pass


def correr(orden, cwd=RAIZ, entorno=None, espera=900, entrada=None):
    r = subprocess.run([str(x) for x in orden], cwd=cwd, env={**os.environ, **(entorno or {})}, capture_output=True, timeout=espera,
                       input=entrada)
    salida = (r.stdout + r.stderr).decode('utf-8', 'replace')
    if r.returncode != 0:
        cola = '\n'.join(l for l in salida.splitlines() if l.strip())[-3500:]
        raise AssertionError(f'terminó con código {r.returncode}:\n{cola}')
    return salida


def paso(nombre, funcion):
    print(f'• {nombre} ...', flush=True)
    inicio = time.time()
    try:
        detalle = funcion() or ''
        estado = 'OK'
    except Omitido as e:
        estado, detalle = 'OMITIDO', str(e)
    except (AssertionError, subprocess.TimeoutExpired, OSError, KeyError, TypeError, ValueError, StopIteration) as e:
        estado, detalle = 'FALLA', f'{type(e).__name__}: {e}'
    resultados.append((estado, nombre, detalle, time.time() - inicio))
    print(f'  {estado} ({time.time() - inicio:.0f} s) {detalle if estado != "FALLA" else ""}', flush=True)
    if estado == 'FALLA':
        print('\n'.join('    ' + l for l in detalle.splitlines()), flush=True)
    return estado == 'OK'


def buscar(nombre, *alternativas):
    for candidato in (shutil.which(nombre), *alternativas):
        if candidato and Path(candidato).exists():
            return str(candidato)
    raise Omitido(f'no se encontró {nombre}')


def php():
    ejecutable = buscar('php', r'C:\xampp\php\php.exe')
    extra = []
    if correr([ejecutable, '-r', "echo extension_loaded('gd') ? 1 : 0;"]).strip() != '1':
        extra = ['-d', 'extension=gd']
    return [ejecutable, *extra]


def flutter():
    return buscar('flutter', r'C:\flutter\bin\flutter.bat')


def docker():
    ejecutable = buscar('docker')
    if subprocess.run([ejecutable, 'info'], capture_output=True).returncode != 0:
        raise Omitido('Docker no está en ejecución')
    return ejecutable


def git(*args):
    return correr([buscar('git'), '-C', RAIZ, *args])


# ------------------------------------------------------------------ repositorio
SENSIBLES = re.compile(r'(^|/)(\.env(\.(?!example|docker\.example)[\w.]+)?|key\.properties|local\.properties|google-services\.json|auth\.json|id_rsa)$'
                       r'|\.(jks|keystore|p12|pfx|pem|sqlite|dump|bak|apk|aab)$', re.I)
CLAVES = re.compile(r'\b(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}|github_pat_\w{30,}|dckr_pat_[\w\-]{20,}|\bAKIA[0-9A-Z]{16}\b|AIza[0-9A-Za-z_\-]{35}'
                    r'|-----BEGIN [A-Z ]*PRIVATE KEY-----|base64:[A-Za-z0-9+/]{43}=|\bsk-[A-Za-z0-9_\-]{24,}')


def sin_archivos_sensibles():
    archivos = git('ls-files', '--cached', '--others', '--exclude-standard').splitlines()
    malos = [a for a in archivos if SENSIBLES.search(a)]
    assert not malos, f'archivos que no deben publicarse: {malos[:10]}'
    return f'{len(archivos)} archivos revisados'


def sin_claves():
    assert not CLAVES.search(git('log', '--all', '-p', '--no-color', '--unified=0')), 'hay una clave o token en el historial'
    nuevos = git('ls-files', '--others', '--modified', '--exclude-standard').splitlines()
    for a in nuevos:
        ruta = RAIZ / a
        if ruta.is_file() and ruta.stat().st_size < 2_000_000:
            assert not CLAVES.search(ruta.read_text('utf-8', 'replace')), f'hay una clave en {a}'
    return 'historial y cambios sin publicar'


def sin_conflictos():
    r = subprocess.run(['git', '-C', str(RAIZ), 'grep', '-n', '-E', '^(<<<<<<<|>>>>>>>) ', '--', '.'], capture_output=True)
    assert r.returncode == 1, 'quedaron marcas de conflicto:\n' + r.stdout.decode('utf-8', 'replace')[:1500]


def configuracion_segura():
    compose = (WEB / 'docker-compose.yml').read_text('utf-8')
    assert 'APP_DEBUG: "false"' in compose, 'Docker debe desactivar el modo depuración'
    assert '"127.0.0.1:${PMA_PORT:-8081}:80"' in compose, 'phpMyAdmin solo debe abrirse desde la propia computadora'
    ignorados = (WEB / '.dockerignore').read_text('utf-8').split()
    assert '.env' in ignorados and '.env.*' in ignorados, 'la imagen no debe incluir archivos .env'
    for nombre in ('.env.example', '.env.docker.example'):
        texto = (WEB / nombre).read_text('utf-8')
        assert not re.search(r'(?m)^APP_KEY=\S+', texto), f'{nombre} no debe traer una APP_KEY'


# ------------------------------------------------------------------ web
def web_pruebas():
    assert (WEB / 'vendor' / 'autoload.php').exists(), 'faltan dependencias: ejecute composer install en rsu-proyecto'
    salida = correr([*php(), 'vendor/bin/phpunit', '--no-progress'], cwd=WEB)
    return re.sub(r'\x1b\[[0-9;]*m', '', salida).strip().splitlines()[-1]


def web_estilo():
    correr([*php(), 'vendor/bin/pint', '--test'], cwd=WEB)


def web_javascript():
    node = buscar('node')
    archivos = sorted((WEB / 'public' / 'js').rglob('*.js'))
    for a in archivos:
        correr([node, '--check', a])
    return f'{len(archivos)} archivos sin errores de sintaxis'


# ------------------------------------------------------------------ aplicaciones
def app_pruebas(app):
    def funcion():
        f = flutter()
        correr([f, '--no-version-check', 'pub', 'get'], cwd=RAIZ / app)
        correr([f, '--no-version-check', 'analyze'], cwd=RAIZ / app)
        salida = correr([f, '--no-version-check', 'test'], cwd=RAIZ / app)
        hechas = re.findall(r'\+(\d+)(?: ~\d+)?: All tests passed', salida)
        return f'análisis sin avisos; {hechas[-1] if hechas else "?"} pruebas'
    return funcion


def app_apk(app):
    def funcion():
        correr([flutter(), '--no-version-check', 'build', 'apk', '--debug', '--dart-define=API_URL=http://10.0.2.2:8000'], cwd=RAIZ / app, espera=1800)
        return f'{app}/build/app/outputs/flutter-apk/app-debug.apk'
    return funcion


# ------------------------------------------------------------------ seguridad
def dependencias():
    d = docker()
    candados = ['rsu-proyecto/composer.lock', 'rsu-proyecto/package-lock.json', 'RSUMobile/pubspec.lock', 'RSUClientMobile/pubspec.lock']
    argumentos = [x for c in candados for x in ('-L', f'/src/{c}')]
    correr([d, 'run', '--rm', '-v', f'{RAIZ}:/src:ro', 'ghcr.io/google/osv-scanner:latest', 'scan', 'source', *argumentos])
    return 'sin vulnerabilidades conocidas en PHP, JavaScript y Dart'


def secretos():
    correr([docker(), 'run', '--rm', '-v', f'{RAIZ}:/repo:ro', 'ghcr.io/gitleaks/gitleaks:latest', 'git', '/repo', '--no-banner', '--redact', '--verbose'])
    return 'gitleaks no encontró secretos en el historial'


# ------------------------------------------------------------------ integración
class Entorno:
    """Copia aislada de la web en Docker, con claves aleatorias que se descartan al terminar."""

    def __init__(self, carpeta):
        self.base = f'http://127.0.0.1:{PUERTO}'
        self.clave_admin = 'T' + secrets.token_hex(12) + 'a9'
        self.env = Path(carpeta) / 'verificacion.env'
        self.env.write_text(f'WEB_PORT={PUERTO}\nAPP_URL={self.base}\nRSU_IMAGE=rsu-verificacion:local\nDB_PASSWORD=T{secrets.token_hex(12)}a9\n'
                            f'MYSQL_ROOT_PASSWORD=T{secrets.token_hex(12)}a9\nADMIN_PASSWORD={self.clave_admin}\nSEED_DEMO=true\n', encoding='utf-8')

    def compose(self, *args, espera=1800):
        return correr([docker(), 'compose', '-p', 'rsu-verificacion', '-f', WEB / 'docker-compose.yml', '-f', RAIZ / 'pruebas' / 'docker-verificacion.yml',
                       '--env-file', self.env, *args], espera=espera)


def integracion(carga):
    contrato = Path(tempfile.mkdtemp(prefix='rsu-contrato-'))
    entorno = Entorno(contrato)
    listo = False

    def levantar():
        entorno.compose('up', '-d', '--build', '--wait', '--wait-timeout', '600', 'db', 'app', 'web')
        correr([docker(), 'exec', '-u', 'www-data', 'rsu-verificacion-app', 'php', 'artisan', 'db:seed', '--class=EscenarioMovilSeeder', '--force'])
        return 'imagen construida, base migrada y datos de ejemplo'

    def escenario():
        sys.path.insert(0, str(RAIZ / 'pruebas'))
        from integracion import ejecutar

        def con_carga(ruta):
            if not carga:
                return
            guion = (WEB / 'tests' / 'carga' / 'seguimiento.js').read_bytes()
            correr([docker(), 'run', '--rm', '-i', '--network', 'rsu-verificacion_rsu_red', '-e', 'BASE=http://web', '-e', f'RUTA={ruta}',
                    '-e', f'CIUDADANOS={carga}', 'grafana/k6', 'run', '-'], entrada=guion, espera=600)
            print(f'    carga con {carga} ciudadanos: sin errores y 95 % bajo 1 segundo', flush=True)

        hechas = ejecutar(entorno.base, {'admin': ('admin@rsu.local', entorno.clave_admin)}, contrato, con_carga)
        return f'{len(hechas)} comprobaciones entre la web y las dos aplicaciones' + (f', más carga de {carga}' if carga else '')

    def contrato_de(app):
        def funcion():
            salida = correr([flutter(), '--no-version-check', 'test', 'test/contrato_test.dart'], cwd=RAIZ / app, entorno={'RSU_CONTRATO': str(contrato)})
            assert 'All tests passed' in salida and '~' not in salida.splitlines()[-1], 'las pruebas de contrato se omitieron'
            return 'la aplicación lee las respuestas reales del servidor'
        return funcion

    try:
        listo = paso('Integración: levantar una web nueva en Docker', levantar)
        if listo and paso('Integración: recorrido completo entre los tres proyectos', escenario):
            for app in APPS:
                paso(f'Integración: {app} entiende al servidor', contrato_de(app))
        elif not listo:
            resultados.append(('OMITIDO', 'Integración: recorrido completo', 'la web no se levantó', 0))
    finally:
        try:
            entorno.compose('down', '-v', '--rmi', 'local', espera=300)
        except (AssertionError, Omitido, subprocess.TimeoutExpired) as e:
            print('  aviso: no se pudo limpiar el entorno de verificación:', e)
        shutil.rmtree(contrato, ignore_errors=True)


def main():
    p = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    p.add_argument('--rapido', action='store_true', help='sin Docker')
    p.add_argument('--carga', type=int, default=0, metavar='N', help='prueba de carga con N ciudadanos')
    p.add_argument('--apk', action='store_true', help='compilar los instaladores')
    args = p.parse_args()

    paso('Repositorio: sin archivos sensibles', sin_archivos_sensibles)
    paso('Repositorio: sin claves ni tokens', sin_claves)
    paso('Repositorio: sin conflictos a medio resolver', sin_conflictos)
    paso('Seguridad: configuración de despliegue', configuracion_segura)
    paso('Web: pruebas automáticas', web_pruebas)
    paso('Web: estilo del código', web_estilo)
    paso('Web: JavaScript del panel', web_javascript)
    for app in APPS:
        paso(f'{app}: análisis y pruebas', app_pruebas(app))
    if args.apk:
        for app in APPS:
            paso(f'{app}: compilar instalador', app_apk(app))

    if args.rapido:
        resultados.append(('OMITIDO', 'Seguridad externa e integración', 'se pidió --rapido', 0))
    else:
        paso('Seguridad: dependencias con fallas conocidas', dependencias)
        paso('Seguridad: secretos en el historial', secretos)
        try:
            docker()
            integracion(args.carga)
        except Omitido as e:
            resultados.append(('OMITIDO', 'Integración', str(e), 0))

    print('\n' + '=' * 78)
    for estado, nombre, detalle, _ in resultados:
        print(f'{estado:<8} {nombre}' + (f' — {detalle}' if detalle and estado != 'FALLA' else ''))
    fallas = sum(r[0] == 'FALLA' for r in resultados)
    omitidos = sum(r[0] == 'OMITIDO' for r in resultados)
    print('=' * 78)
    if fallas:
        print(f'NO PUBLICAR: {fallas} comprobación(es) con fallas.')
        return 1
    if omitidos:
        print(f'INCOMPLETO: sin fallas, pero {omitidos} comprobación(es) no se ejecutaron.')
        return 2
    print(f'APROBADO: {len(resultados)} comprobaciones sin fallas.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
