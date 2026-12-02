#!/bin/sh
set -eu

SMOKE_TIMEOUT="${SMOKE_TIMEOUT:-45}"
SMOKE_INTERVAL="${SMOKE_INTERVAL:-2}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.yml}"
VERIFY_RESTART="${VERIFY_RESTART:-0}"
NGINX_PORT="${NGINX_PORT:-8080}"
BACKEND_HOST="${BACKEND_HOST:-backend}"
BACKEND_INTERNAL_PORT="${PORT:-3000}"
DATA_FILE_PATH="${DATA_FILE:-/app/data/cities.json}"

fail_with_diagnostics() {
  echo "[smoke_test] ERROR: $1" >&2
  echo "--- docker compose ps ---" >&2
  docker compose -f "$COMPOSE_FILE" ps >&2 || true
  echo "--- docker compose logs --tail=80 ---" >&2
  docker compose -f "$COMPOSE_FILE" logs --tail=80 >&2 || true
  exit 1
}

wait_for_proxy_health() {
  elapsed=0
  attempt=1
  while :; do
    if health_res=$(docker compose -f "$COMPOSE_FILE" exec -T frontend \
      wget -qO- "http://127.0.0.1:${NGINX_PORT}/health" 2>/dev/null); then
      if printf '%s' "$health_res" | grep -q '"status":"ok"'; then
        echo "[smoke_test] Proxy /health OK en intento ${attempt}: ${health_res}"
        return 0
      fi
    fi

    if [ "$elapsed" -ge "$SMOKE_TIMEOUT" ]; then
      fail_with_diagnostics "Timeout (${SMOKE_TIMEOUT}s) esperando /health a través de frontend:${NGINX_PORT}"
    fi

    attempt=$((attempt + 1))
    elapsed=$((elapsed + SMOKE_INTERVAL))
    sleep "$SMOKE_INTERVAL"
  done
}

echo "[smoke_test] 1/5 Esperando disponibilidad del stack (timeout=${SMOKE_TIMEOUT}s)..."
wait_for_proxy_health

echo "[smoke_test] 2/5 Verificando comunicación directa inter-contenedor (frontend -> ${BACKEND_HOST}:${BACKEND_INTERNAL_PORT})..."
direct_res=$(docker compose -f "$COMPOSE_FILE" exec -T frontend \
  wget -qO- "http://${BACKEND_HOST}:${BACKEND_INTERNAL_PORT}/health" 2>&1) || \
  fail_with_diagnostics "Falló resolución DNS o conexión frontend -> ${BACKEND_HOST}:${BACKEND_INTERNAL_PORT}: ${direct_res}"
printf '%s' "$direct_res" | grep -q '"status":"ok"' || \
  fail_with_diagnostics "Respuesta inesperada en /health directo: ${direct_res}"
printf '%s' "$direct_res" | grep -q '"service":"city-explorer-backend"' || \
  fail_with_diagnostics "Servicio inesperado en /health directo: ${direct_res}"
echo "[smoke_test] Comunicación DNS directa OK: ${direct_res}"

echo "[smoke_test] 3/5 Verificando interfaz web y permisos del volumen /var/cache/nginx..."
docker compose -f "$COMPOSE_FILE" exec -T frontend sh -c \
  "test -w /var/cache/nginx && wget -qO- http://127.0.0.1:${NGINX_PORT}/ | grep -q 'City Explorer'" || \
  fail_with_diagnostics "Falló la entrega del HTML principal o /var/cache/nginx no es escribible"
echo "[smoke_test] Frontend HTML y volumen nginx-cache escribible OK"

echo "[smoke_test] 4/5 Verificando proxy inverso GET /api/cities?q=colombia..."
filter_res=$(docker compose -f "$COMPOSE_FILE" exec -T frontend \
  wget -qO- "http://127.0.0.1:${NGINX_PORT}/api/cities?q=colombia" 2>&1) || \
  fail_with_diagnostics "Falló GET /api/cities?q=colombia vía proxy Nginx: ${filter_res}"
printf '%s' "$filter_res" | grep -q '"count":2' || \
  fail_with_diagnostics "Se esperaba count:2 para colombia y se recibió: ${filter_res}"
echo "[smoke_test] Proxy GET /api/cities?q=colombia OK (count=2)"

SMOKE_CITY="SmokeCity-$(date +%s)"
echo "[smoke_test] 5/5 Verificando flujo E2E POST -> GET -> volumen (${SMOKE_CITY})..."
e2e_res=$(docker compose -f "$COMPOSE_FILE" exec -T -e SMOKE_CITY="$SMOKE_CITY" -e NGINX_PORT="$NGINX_PORT" backend \
  node -e '
    (async () => {
      const city = process.env.SMOKE_CITY;
      const port = process.env.NGINX_PORT || "8080";
      const base = `http://frontend:${port}/api/cities`;
      const postRes = await fetch(base, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: city,
          country: "Testland",
          continent: "América",
          population: 123456
        })
      });
      const postBody = await postRes.json();
      if (postRes.status !== 201) {
        throw new Error(`POST status=${postRes.status} body=${JSON.stringify(postBody)}`);
      }
      const getRes = await fetch(`${base}?q=${encodeURIComponent(city)}`);
      const getBody = await getRes.json();
      if (getRes.status !== 200 || getBody.count !== 1) {
        throw new Error(`GET status=${getRes.status} body=${JSON.stringify(getBody)}`);
      }
      console.log(JSON.stringify({ created: postBody.data.id, queriedCount: getBody.count }));
    })().catch((err) => {
      console.error(err.message);
      process.exit(1);
    });
  ' 2>&1) || fail_with_diagnostics "Falló flujo E2E POST->GET vía http://frontend:${NGINX_PORT}: ${e2e_res}"

docker compose -f "$COMPOSE_FILE" exec -T backend grep -q "$SMOKE_CITY" "$DATA_FILE_PATH" || \
  fail_with_diagnostics "La ciudad ${SMOKE_CITY} no se encontró persistida en ${DATA_FILE_PATH}"
echo "[smoke_test] Flujo E2E POST -> GET -> volumen JSON OK: ${e2e_res}"

if [ "$VERIFY_RESTART" = "1" ]; then
  echo "[smoke_test] Extra: verificando persistencia tras reiniciar contenedor backend..."
  docker compose -f "$COMPOSE_FILE" restart backend >/dev/null
  wait_for_proxy_health
  restart_res=$(docker compose -f "$COMPOSE_FILE" exec -T frontend \
    wget -qO- "http://127.0.0.1:${NGINX_PORT}/api/cities?q=${SMOKE_CITY}" 2>&1) || \
    fail_with_diagnostics "Falló consulta tras restart de backend: ${restart_res}"
  printf '%s' "$restart_res" | grep -q '"count":1' || \
    fail_with_diagnostics "La ciudad ${SMOKE_CITY} no persistió tras restart: ${restart_res}"
  echo "[smoke_test] Persistencia en volumen cities-data tras restart OK"
fi

echo "[smoke_test] TODAS LAS VERIFICACIONES INTER-CONTENEDOR PASARON."
