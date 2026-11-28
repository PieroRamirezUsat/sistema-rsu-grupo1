// Prueba de carga del seguimiento: muchos ciudadanos siguiendo el mismo camión (herramienta k6, https://k6.io).
//
//   Requiere un recorrido en curso. Desde la carpeta rsu-proyecto, con Docker levantado:
//
//   docker run --rm -i -e BASE=http://host.docker.internal:8080 -e RUTA=/api/vivo/<clave> -e CIUDADANOS=1000 \
//       grafana/k6 run - < tests/carga/seguimiento.js
//
//   La RUTA es el campo «en_vivo.ruta» de GET /api/ciudadano/programaciones/{id}/seguimiento.
import { check, sleep } from 'k6';
import http from 'k6/http';
import { Rate } from 'k6/metrics';

const BASE = __ENV.BASE || 'http://host.docker.internal:8080';
const CIUDADANOS = Number(__ENV.CIUDADANOS || 1000);
const reutilizadas = new Rate('respuestas_desde_la_copia_de_nginx');

export const options = {
    scenarios: {
        ciudadanos: {
            executor: 'ramping-vus',
            startVUs: 0,
            stages: [
                { duration: __ENV.SUBIDA || '30s', target: CIUDADANOS },
                { duration: __ENV.DURACION || '60s', target: CIUDADANOS },
                { duration: '5s', target: 0 },
            ],
        },
    },
    thresholds: {
        http_req_duration: ['p(95)<1000'],   // el 95 % responde en menos de 1 segundo
        http_req_failed: ['rate==0'],        // sin errores
        checks: ['rate==1'],
    },
};

export function setup() {
    if (!__ENV.RUTA) throw new Error('Falta la variable RUTA (ver las instrucciones al inicio del archivo).');
}

export default function () {
    const r = http.get(`${BASE}${__ENV.RUTA}`, { headers: { Accept: 'application/json' }, tags: { name: 'foto en vivo' } });
    check(r, { 'responde 200': (x) => x.status === 200, 'recorrido en curso': (x) => x.status === 200 && x.json('estado') === 'en_curso' });
    const copia = r.headers['X-Cache'];
    if (copia) reutilizadas.add(copia !== 'MISS' && copia !== 'EXPIRED');
    sleep(5 + Math.random());   // el mismo ritmo que la aplicación
}
