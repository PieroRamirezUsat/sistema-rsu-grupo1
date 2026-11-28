"""Prueba de extremo a extremo de los tres proyectos contra un servidor RSU recién instalado (con datos de ejemplo).

Hace lo mismo que las dos aplicaciones y el panel web: el conductor inicia un recorrido y envía ubicaciones, el ciudadano
lo sigue, la web lo muestra, se finaliza y se califica. De paso comprueba la seguridad entre ellos. Guarda las respuestas
reales del servidor para que las pruebas de cada aplicación confirmen que las saben leer.

La llama verificar.py; no está pensada para ejecutarse contra un servidor con datos reales.
"""
import datetime as dt
import http.cookiejar
import json
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path


class Cliente:
    """Un visitante HTTP con sus propias cookies. No sigue redirecciones, para poder comprobarlas."""

    class _SinRedireccion(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args, **kwargs):
            return None

    def __init__(self, base):
        self.base = base
        self.cookies = http.cookiejar.CookieJar()
        self.abridor = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.cookies), self._SinRedireccion())

    def pedir(self, metodo, ruta, token=None, datos=None, formulario=None, cabeceras=None):
        h = {'Accept': 'application/json', **(cabeceras or {})}
        cuerpo = None
        if datos is not None:
            cuerpo, h['Content-Type'] = json.dumps(datos).encode(), 'application/json'
        if formulario is not None:
            cuerpo, h['Content-Type'] = urllib.parse.urlencode(formulario).encode(), 'application/x-www-form-urlencoded'
        if token:
            h['Authorization'] = f'Bearer {token}'
        try:
            r = self.abridor.open(urllib.request.Request(self.base + ruta, data=cuerpo, headers=h, method=metodo), timeout=60)
        except urllib.error.HTTPError as e:
            r = e
        texto = r.read().decode('utf-8', 'replace')
        try:
            cuerpo_json = json.loads(texto)
        except ValueError:
            cuerpo_json = None
        return Respuesta(r.getcode(), {k.lower(): v for k, v in r.headers.items()}, texto, cuerpo_json)


class Respuesta:
    def __init__(self, estado, cabeceras, texto, json_):
        self.estado, self.cabeceras, self.texto, self.json = estado, cabeceras, texto, json_


def ejecutar(base, claves, carpeta_contrato, durante_el_recorrido=None):
    """claves = {'admin': (correo, clave)}. Devuelve la lista de comprobaciones superadas; lanza AssertionError si falla una."""
    hechas = []
    contrato = Path(carpeta_contrato)
    contrato.mkdir(parents=True, exist_ok=True)

    def comprobar(condicion, que, detalle=''):
        assert condicion, f'{que} {detalle}'.strip()
        hechas.append(que)

    def guardar(nombre, respuesta):
        (contrato / f'{nombre}.json').write_text(json.dumps(respuesta.json, ensure_ascii=False), encoding='utf-8')

    anonimo, web, conductor, ciudadano = Cliente(base), Cliente(base), Cliente(base), Cliente(base)

    # ---------- Web: disponibilidad y seguridad básica ----------
    comprobar(anonimo.pedir('GET', '/up').estado == 200, 'la web está disponible')
    r = anonimo.pedir('GET', '/admin/seguimiento', cabeceras={'Accept': 'text/html'})
    comprobar(r.estado == 302 and '/login' in r.cabeceras.get('location', ''), 'sin sesión, el panel envía al inicio de sesión', f'({r.estado})')
    for ruta in ('/.env', '/.git/config', '/storage/logs/laravel.log', '/composer.json', '/vendor/autoload.php'):
        r = anonimo.pedir('GET', ruta)
        comprobar(r.estado in (403, 404) and 'APP_KEY' not in r.texto and 'DB_PASSWORD' not in r.texto, f'no se puede descargar {ruta}', f'({r.estado})')
    r = anonimo.pedir('GET', '/api/no-existe')
    comprobar(r.estado == 404 and '"trace"' not in r.texto and '/var/www' not in r.texto, 'los errores no muestran detalles internos')

    pagina = web.pedir('GET', '/login', cabeceras={'Accept': 'text/html'})
    for cabecera in ('x-frame-options', 'x-content-type-options', 'referrer-policy'):
        comprobar(cabecera in pagina.cabeceras, f'la web envía la cabecera de seguridad {cabecera}')
    comprobar('x-powered-by' not in pagina.cabeceras, 'la web no anuncia la versión de PHP')
    cookie_de_sesion = next((v for k, v in pagina.cabeceras.items() if k == 'set-cookie'), '')
    comprobar('httponly' in cookie_de_sesion.lower() or any(c.has_nonstandard_attr('httponly') or c.has_nonstandard_attr('HttpOnly') for c in web.cookies),
              'las cookies de sesión no son legibles por JavaScript')

    def testigo(texto):
        hallado = re.search(r'name="_token"\s+value="([^"]+)"', texto) or re.search(r'name="csrf-token"\s+content="([^"]+)"', texto)
        assert hallado, 'la página de ingreso no trae el testigo CSRF'
        return hallado.group(1)

    r = anonimo.pedir('POST', '/login', formulario={'email': claves['admin'][0], 'password': claves['admin'][1]}, cabeceras={'Accept': 'text/html'})
    comprobar(r.estado == 419, 'un formulario sin testigo CSRF es rechazado', f'({r.estado})')
    web.pedir('POST', '/login', formulario={'_token': testigo(pagina.texto), 'email': claves['admin'][0], 'password': 'clave-equivocada'}, cabeceras={'Accept': 'text/html'})
    comprobar(web.pedir('GET', '/admin').estado != 200, 'una contraseña equivocada no da acceso')
    pagina = web.pedir('GET', '/login', cabeceras={'Accept': 'text/html'})
    r = web.pedir('POST', '/login', formulario={'_token': testigo(pagina.texto), 'email': claves['admin'][0], 'password': claves['admin'][1]}, cabeceras={'Accept': 'text/html'})
    comprobar(r.estado == 302, 'el administrador inicia sesión', f'({r.estado})')
    r = web.pedir('GET', '/admin', cabeceras={'Accept': 'text/html'})
    comprobar(r.estado == 200 and 'Bienvenido' in r.texto, 'el panel se abre con la sesión')

    intentos = Cliente(base)
    estados = []
    for _ in range(8):
        t = testigo(intentos.pedir('GET', '/login', cabeceras={'Accept': 'text/html'}).texto)
        estados.append(intentos.pedir('POST', '/login', formulario={'_token': t, 'email': 'intruso@rsu.test', 'password': 'x'}).estado)
    comprobar(429 in estados, 'el ingreso a la web se bloquea tras varios intentos fallidos', str(estados))

    # ---------- Aplicación del conductor ----------
    r = conductor.pedir('POST', '/api/conductor/login', datos={'email': 'carlos.guerrero@conductor.test', 'password': 'secret123', 'dispositivo': 'verificacion'})
    comprobar(r.estado == 200, 'el conductor inicia sesión', f'({r.estado}) {r.texto[:200]}')
    guardar('conductor_login', r)
    del_conductor = r.json['token']
    r = conductor.pedir('GET', '/api/conductor/programaciones/hoy', del_conductor)
    comprobar(r.estado == 200 and r.json['data'] and r.json['data']['puede_iniciar'], 'tiene una programación lista para iniciar', r.texto[:300])
    guardar('conductor_hoy', r)
    programacion = r.json['data']['id']
    zona = r.json['data']['zona']['id']
    guardar('conductor_programaciones', conductor.pedir('GET', '/api/conductor/programaciones', del_conductor))
    r = conductor.pedir('POST', f'/api/conductor/programaciones/{programacion}/recorrido', del_conductor, datos={})
    comprobar(r.estado == 201, 'inicia el recorrido', f'({r.estado}) {r.texto[:200]}')
    recorrido = r.json['data']['id']
    comprobar(conductor.pedir('POST', f'/api/conductor/programaciones/{programacion}/recorrido', del_conductor, datos={}).estado == 422, 'no puede iniciarlo dos veces')

    def ubicaciones(cuantas, desde=0):
        ahora = dt.datetime.now(dt.timezone.utc)
        return [{'lat': -6.7580 + (desde + i) * 0.0001, 'lng': -79.8430, 'precision': 5, 'momento': ahora.isoformat()} for i in range(cuantas)]

    r = conductor.pedir('POST', f'/api/conductor/recorridos/{recorrido}/puntos', del_conductor, datos={'puntos': ubicaciones(5)})
    comprobar(r.estado == 200 and r.json['registrados'] == 5, 'el servidor registra las ubicaciones', r.texto[:200])
    viejo = ubicaciones(1)
    viejo[0]['momento'] = (dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=1)).isoformat()
    r = conductor.pedir('POST', f'/api/conductor/recorridos/{recorrido}/puntos', del_conductor, datos={'puntos': viejo})
    comprobar(r.json['descartados'] == 1, 'descarta ubicaciones fuera del recorrido')
    r = conductor.pedir('POST', f'/api/conductor/recorridos/{recorrido}/puntos', del_conductor, datos={'puntos': [{'lat': 999, 'lng': 0, 'momento': 'ayer'}]})
    comprobar(r.estado == 422, 'rechaza coordenadas inválidas', f'({r.estado})')
    guardar('conductor_recorrido', conductor.pedir('GET', '/api/conductor/recorridos/actual', del_conductor))

    # ---------- Aplicación del ciudadano ----------
    r = ciudadano.pedir('GET', '/api/ciudadano/zonas')
    comprobar(r.estado == 200, 'las zonas se listan al registrarse')
    guardar('ciudadano_zonas', r)
    otra_zona = next(z['id'] for z in r.json['data'] if z['id'] != zona)

    def registrar(dni, correo, zona_id):
        return ciudadano.pedir('POST', '/api/ciudadano/registro', datos={'dni': dni, 'nombre': 'Rosa', 'apellidos': 'Vecina', 'email': correo,
                                                                         'password': 'Vecina12345', 'zone_id': zona_id, 'dispositivo': 'verificacion'})

    r = registrar('79990001', 'rosa.verificacion@ciudadano.test', zona)
    comprobar(r.estado in (200, 201), 'un ciudadano se registra', f'({r.estado}) {r.texto[:200]}')
    guardar('ciudadano_login', r)
    del_vecino = r.json['token']
    del_forastero = registrar('79990002', 'otra.zona@ciudadano.test', otra_zona).json['token']

    r = ciudadano.pedir('GET', '/api/ciudadano/programaciones', del_vecino)
    comprobar(any(p['id'] == programacion and (p['recorrido'] or {}).get('estado') == 'en_curso' for p in r.json['data']), 've el camión de su zona en ruta')
    guardar('ciudadano_programaciones', r)
    guardar('ciudadano_programacion', ciudadano.pedir('GET', f'/api/ciudadano/programaciones/{programacion}', del_vecino))
    r = ciudadano.pedir('GET', f'/api/ciudadano/programaciones/{programacion}/seguimiento', del_vecino)
    comprobar(r.estado == 200 and r.json['en_vivo'] and len(r.json['puntos']) == 5, 'abre el seguimiento y recibe la dirección en vivo', r.texto[:300])
    guardar('ciudadano_seguimiento', r)
    viva = r.json['en_vivo']['ruta']
    r = ciudadano.pedir('GET', f'/api/ciudadano/programaciones/{programacion}/seguimiento', del_forastero)
    comprobar(r.estado == 404, 'un ciudadano de otra zona no puede seguirlo', f'({r.estado})')

    # ---------- Foto en vivo (la que consultan miles de teléfonos) ----------
    r = anonimo.pedir('GET', viva)
    comprobar(r.estado == 200 and r.json['estado'] == 'en_curso' and len(r.json['puntos']) == 5, 'la foto en vivo entrega las ubicaciones', r.texto[:200])
    guardar('ciudadano_foto', r)
    comprobar(sorted(r.json) == ['anterior_id', 'cada', 'estado', 'puntos'] and not re.search(r'Carlos|Guerrero|@|dni|conductor|placa', r.texto, re.I),
              'la foto en vivo no lleva datos personales')
    comprobar('set-cookie' not in r.cabeceras, 'la foto en vivo no crea sesiones')
    comprobar(anonimo.pedir('GET', viva).cabeceras.get('x-cache') == 'HIT', 'nginx reutiliza la respuesta')
    comprobar(anonimo.pedir('GET', '/api/vivo/' + 'A' * 40).estado == 404, 'una clave inventada no encuentra nada')

    # ---------- Cada llave abre solo su puerta ----------
    comprobar(anonimo.pedir('GET', '/api/conductor/programaciones/hoy').estado == 401, 'la API del conductor exige sesión')
    comprobar(anonimo.pedir('GET', '/api/ciudadano/programaciones').estado == 401, 'la API del ciudadano exige sesión')
    comprobar(ciudadano.pedir('GET', '/api/conductor/programaciones/hoy', del_vecino).estado in (401, 403), 'el token del ciudadano no sirve como conductor')
    comprobar(conductor.pedir('GET', '/api/ciudadano/programaciones', del_conductor).estado in (401, 403), 'el token del conductor no sirve como ciudadano')
    for nombre, token in (('conductor', del_conductor), ('ciudadano', del_vecino)):
        r = anonimo.pedir('GET', '/admin/seguimiento/datos', token)
        comprobar(r.estado in (401, 403), f'el token del {nombre} no abre el panel web', f'({r.estado})')

    # ---------- La web muestra el mismo recorrido ----------
    r = web.pedir('GET', '/admin/seguimiento', cabeceras={'Accept': 'text/html'})
    comprobar(r.estado == 200 and 'mapaSeguimiento' in r.texto, 'la pantalla de seguimiento se abre en la web')
    for recurso in ('/js/tads/seguimiento.js', '/css/tads-seguimiento.css', '/vendor/leaflet/leaflet.js'):
        comprobar(anonimo.pedir('GET', recurso).estado == 200, f'la web sirve {recurso}')
    r = web.pedir('GET', '/admin/seguimiento/datos?con_zonas=1', cabeceras={'X-Requested-With': 'XMLHttpRequest'})
    fila = next((x for x in (r.json or {}).get('recorridos', []) if x['id'] == recorrido), None)
    comprobar(fila and fila['estado'] == 'en_ruta' and fila['total_puntos'] == 5, 'la web ve el recorrido en ruta con las mismas ubicaciones', r.texto[:300])
    comprobar(len(r.json['puntos'][str(recorrido)]) == 5, 'la web recibe la trayectoria')

    limitado = Cliente(base)
    t = testigo(limitado.pedir('GET', '/login', cabeceras={'Accept': 'text/html'}).texto)
    limitado.pedir('POST', '/login', formulario={'_token': t, 'email': 'asistencia@rsu.test', 'password': 'Perfil12345'}, cabeceras={'Accept': 'text/html'})
    r = limitado.pedir('GET', '/admin/seguimiento/datos', cabeceras={'X-Requested-With': 'XMLHttpRequest'})
    comprobar(r.estado == 403, 'un usuario del panel sin permiso no ve los recorridos', f'({r.estado})')

    if durante_el_recorrido:
        durante_el_recorrido(viva)

    # ---------- Cierre y calificación ----------
    r = conductor.pedir('POST', f'/api/conductor/recorridos/{recorrido}/finalizar', del_conductor, datos={'observacion': 'Verificación completa.'})
    comprobar(r.estado == 200, 'el conductor finaliza el recorrido', r.texto[:200])
    guardar('conductor_finalizado', r)
    guardar('conductor_historial', conductor.pedir('GET', '/api/conductor/recorridos', del_conductor))
    time.sleep(4)   # la copia en vivo vence
    r = anonimo.pedir('GET', viva)
    comprobar(r.json['estado'] == 'completado' and r.json['puntos'] == [], 'al terminar, la foto en vivo deja de publicar ubicaciones', r.texto[:200])
    r = ciudadano.pedir('GET', f'/api/ciudadano/programaciones/{programacion}/seguimiento', del_vecino)
    comprobar(r.json['estado'] == 'completado' and r.json['en_vivo'] is None, 'el ciudadano ve el recorrido completado')
    guardar('ciudadano_seguimiento_final', r)
    r = ciudadano.pedir('POST', f'/api/ciudadano/recorridos/{recorrido}/calificacion', del_vecino, datos={'estrellas': 5, 'comentario': '<script>alert(1)</script>'})
    comprobar(r.estado == 201, 'el ciudadano califica el servicio', r.texto[:200])
    r = ciudadano.pedir('POST', f'/api/ciudadano/recorridos/{recorrido}/calificacion', del_vecino, datos={'estrellas': 1})
    comprobar(r.estado == 422, 'no puede calificar dos veces', f'({r.estado})')
    comprobar(ciudadano.pedir('GET', f'/api/ciudadano/recorridos/{recorrido}', del_forastero).estado == 404, 'otra zona no ve ese recorrido')
    guardar('ciudadano_recorrido', ciudadano.pedir('GET', f'/api/ciudadano/recorridos/{recorrido}', del_vecino))
    guardar('ciudadano_historial', ciudadano.pedir('GET', '/api/ciudadano/recorridos', del_vecino))
    r = web.pedir('GET', f'/admin/seguimiento/{recorrido}', cabeceras={'X-Requested-With': 'XMLHttpRequest'})
    comprobar(r.estado == 200 and r.json['recorrido']['estado'] == 'completado' and r.json['opiniones'][0]['estrellas'] == 5, 'la web muestra el recorrido finalizado y su calificación', r.texto[:300])
    comprobar('rosa.verificacion' not in r.texto and '79990001' not in r.texto, 'la calificación no revela quién es el ciudadano')

    # ---------- Probar contraseñas inventando la dirección de origen (al final: agota los límites de ingreso) ----------
    def falsa(i):
        return {'X-Forwarded-For': f'200.48.{i}.{i}'}

    for aplicacion in ('conductor', 'ciudadano'):
        estados = [anonimo.pedir('POST', f'/api/{aplicacion}/login', datos={'email': f'victima.{aplicacion}@rsu.test', 'password': f'intento-{i}'},
                                 cabeceras=falsa(i)).estado for i in range(1, 15)]
        comprobar(429 in estados, f'no se pueden probar contraseñas sin límite en la app del {aplicacion}', str(estados))
    atacante = Cliente(base)
    estados = []
    for i in range(1, 15):
        t = testigo(atacante.pedir('GET', '/login', cabeceras={'Accept': 'text/html'}).texto)
        estados.append(atacante.pedir('POST', '/login', formulario={'_token': t, 'email': 'victima.web@rsu.test', 'password': f'intento-{i}'}, cabeceras=falsa(i)).estado)
    comprobar(429 in estados, 'no se pueden probar contraseñas sin límite en la web', str(estados))

    return hechas
