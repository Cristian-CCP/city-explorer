# 🌎 City Explorer

Aplicación web contenerizada para consultar, filtrar y registrar ciudades del mundo. Diseñada bajo una arquitectura de dos contenedores comunicados sobre una red Docker aislada (`ci-network`), con imágenes base con versiones fijas reproducibles, configuración por variables de entorno (`.env.example`), volúmenes de persistencia y pipelines de integración continua para **Jenkins**, **Travis CI** y **GitHub Actions**.

---

## 1. Arquitectura

- **Contenedor 1 — Backend (`city-explorer-backend:1.0.0`)**: API REST construida sobre `node:20.18.1-alpine3.20` + Express (puerto `3000`). Utiliza un repositorio indexado con búsqueda normalizada precomputada (`O(1)` por token), detección de duplicados mediante `Set` y persistencia automática en el volumen `cities-data` (`/app/data/cities.json`).
- **Contenedor 2 — Frontend (`city-explorer-frontend:1.0.0`)**: Interfaz vanilla HTML/CSS/JS empaquetada con `alpine:3.20.3` y servida por `nginxinc/nginx-unprivileged:1.27.2-alpine3.20` (puerto `8080`). Se configura dinámicamente mediante variables de entorno (`NGINX_PORT`, `BACKEND_HOST`, `BACKEND_PORT`), monta el volumen `nginx-cache` (`/var/cache/nginx`) y actúa como reverse proxy hacia `http://backend:3000` mediante DNS interno de Docker (`127.0.0.11`).

```
Navegador ──GET /api/cities──► frontend:8080 (Nginx) ──GET http://backend:3000/api/cities──► backend:3000
          ◄────── JSON ───────                       ◄──────────────── JSON ────────────────
```

### Endpoints principales

| Método | Ruta | Descripción | Respuesta |
|---|---|---|---|
| `GET` | `/health` | Estado operativo del servicio | `200 {"status":"ok", ...}` |
| `GET` | `/api/cities` | Lista ciudades (soporta `?q=`, `?limit=`, `?offset=`) | `200 {"count":n,"total":t,"data":[...]}` |
| `POST` | `/api/cities` | Registra y persiste una ciudad (`name`, `country`, `continent`, `population`) | `201`, `400`, `409` |

### Estructura del proyecto

```
.
├── backend/
│   ├── src/
│   │   ├── config/index.js               # Configuración centralizada por variables de entorno
│   │   ├── data/cities.js                # Semilla inicial de ciudades
│   │   ├── repositories/cityRepository.js# Repositorio indexado con persistencia en volumen JSON
│   │   ├── app.js                        # Aplicación Express y validaciones
│   │   └── server.js                     # Servidor HTTP con apagado ordenado (SIGTERM)
│   ├── tests/app.test.js                 # Suite de pruebas Jest + Supertest (12 pruebas)
│   ├── package.json
│   ├── Dockerfile                        # Multi-stage con versión fija node:20.18.1-alpine3.20
│   └── .dockerignore
├── frontend/
│   ├── index.html
│   ├── css/styles.css
│   ├── js/app.js
│   ├── nginx.conf                        # Plantilla parametrizada con NGINX_PORT y BACKEND_HOST
│   ├── Dockerfile                        # Multi-stage con alpine:3.20.3 y nginx-unprivileged:1.27.2-alpine3.20
│   └── .dockerignore
├── .env.example                          # Plantilla de variables de entorno sin valores sensibles
├── docker-compose.yml                    # Orquestación con red ci-network y volúmenes nombrados
├── Jenkinsfile
├── .travis.yml
├── .github/workflows/ci.yml
└── README.md
```

---

## 2. Configuración y ejecución rápida

### 1. Variables de entorno (opcional)

El proyecto incluye el archivo `.env.example` con todas las variables soportadas por ambos contenedores:

```bash
cp .env.example .env
```

### 2. Levantar el entorno con Docker Compose

```bash
docker compose up --build -d
```

| Servicio | URL | Volumen montado |
|---|---|---|
| Frontend (Nginx) | http://localhost:8080 | `city-explorer-nginx-cache` (`/var/cache/nginx`) |
| API vía Reverse Proxy | http://localhost:8080/api/cities | — |
| Healthcheck vía Proxy | http://localhost:8080/health | — |
| Backend directo | http://localhost:3000/health | `city-explorer-cities-data` (`/app/data`) |

### 3. Ejecutar pruebas automatizadas

```bash
cd backend
npm ci
npm test
```

---

## 3. Verificación del despliegue

```bash
# Estado de contenedores y healthchecks
docker compose ps

# Inspección de la red bridge y de los volúmenes persistentes
docker network inspect ci-network
docker volume ls | grep city-explorer

# Resolución DNS interna desde el contenedor frontend hacia backend
docker compose exec frontend wget -qO- http://backend:3000/health

# Consultas a la API a través del proxy Nginx
curl -s http://localhost:8080/health
curl -s "http://localhost:8080/api/cities?q=colombia"
curl -s "http://localhost:8080/api/cities?limit=3&offset=0"
```
