# Historial de Cambios (`CHANGELOG.md`)

Todos los cambios notables de **`city-explorer`** se documentan en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y este proyecto sigue [Versionado Semántico (SemVer)](https://semver.org/lang/es/).

## [Unreleased]

- Reservado para el parche verificable de sustentación en vivo (**`v3.0.1`**, planificado en la Fase 6) con el fin de disparar de forma simultánea los tres motores de integración continua (Jenkins LTS local, GitHub Actions y CircleCI con publicación automática en GHCR) manteniendo la trazabilidad entre `main`, este historial y las etiquetas SemVer en GitHub.

## [3.0.0] - 2026-12-02

### Added
- Pipeline en la nube con **CircleCI** ([`.circleci/config.yml`](.circleci/config.yml)) usando executor `machine` (`ubuntu-2404:current`) con Docker Engine y Docker Compose v2 nativos como reemplazo moderno de Codeship:
  - Job `pruebas-e-integracion`: ejecución de `npm run test:ci`, almacenamiento de resultados JUnit (`store_test_results` y `store_artifacts`), levantamiento de contenedores sobre la red privada `ci-network`, verificación inter-contenedor `VERIFY_RESTART=1 sh scripts/smoke_test.sh` y limpieza garantizada con `when: always`.
  - Job `publicar-ghcr` (automático en `main` tras aprobar pruebas e integración): autenticación con `GHCR_USER`/`GHCR_TOKEN`, compilación con etiquetas de trazabilidad (`main`, `build-<N>`, `sha-<commit>`) y metadatos OCI (`org.opencontainers.image.source`), y publicación automática en GitHub Container Registry:
    - `ghcr.io/cristian-ccp/city-explorer-backend`
    - `ghcr.io/cristian-ccp/city-explorer-frontend`
- Visibilidad **pública anónima** en GHCR y vinculación oficial de ambos paquetes con el repositorio `Cristian-CCP/city-explorer`.
- Este archivo [`CHANGELOG.md`](CHANGELOG.md) bajo especificación *Keep a Changelog* y *SemVer* abarcando las Entregas 1, 2 y 3.

### Fixed
- Deshabilitación de attestations OCI por defecto (`--provenance=false --sbom=false`) en los comandos `docker build` del job `publicar-ghcr` (`3b0f136`, PR #4 `411949b`) para resolver el rechazo `error from registry: denied` emitido por GHCR al publicar índices con provenance/SBOM desde containerd/BuildKit.

## [2.0.0] - 2026-12-01

### Added
- Infraestructura completa de **Jenkins LTS (`2.580.2-jdk21`)** contenerizado en `jenkins/` (migrado y adaptado desde el repositorio de referencia `inventario-ci` hacia `city-explorer`), integrada con:
  - **Configuration as Code (JCasC)** (`jenkins/jenkins.yaml`) configurando administrador, Credenciales y Job DSL multi-rama (`*/main` y `*/develop`) fuera de `/usr/share/jenkins/ref/`.
  - **Volumen nombrado persistente** (`city-explorer-jenkins-home`) validado ante reinicios del contenedor.
  - **Jenkins Credentials Store** (`github-ccp-pat`) consumido con `withCredentials` en `Jenkinsfile` sin exposición de secretos en consola (`Bearer ****`).
  - **Docker-outside-of-Docker (DooD)** parametrizado con `DOCKER_GID` sobre Colima/Docker.
  - **Disparo automático real** mediante Webhook proxy `smee.io` (`city-explorer-smee`) y `pollSCM('* * * * *')`.
- Generación de reportes **JUnit XML** en backend mediante `jest-junit` y script `npm run test:ci` (`backend/reportes/junit.xml`).
- Script POSIX inter-contenedor [`scripts/smoke_test.sh`](scripts/smoke_test.sh) compartido por Jenkins, GitHub Actions y CircleCI para validar reintentos de `/health`, DNS interno `frontend -> backend:3000`, proxy Nginx `/api`, persistencia `POST -> GET` en disco y reinicio opcional de contenedores (`VERIFY_RESTART=1`).

### Changed
- Refactorización integral de [`.github/workflows/ci.yml`](.github/workflows/ci.yml) para ejecutarse en `push` (`main`, `develop`), `pull_request` (`main`) y `workflow_dispatch`, con dos jobs encadenados: pruebas unitarias en `node:20.18.1-alpine3.20` (publicando Step Summary y artefacto JUnit con `if: always()`) e integración Docker Compose con `smoke_test.sh` y limpieza garantizada (`if: always()`).
- Evidencia real de puerta de calidad en GitHub Actions y Jenkins mediante defecto controlado de normalización de tildes (`a91a3b0`, corrida fallida `46795421186`), corrección limpia (`0b25a98`, `46795708996`) y fusión por Pull Request #2 (`ed441f9`) sin reescribir historial.
- Alineación de [`docker-compose.yml`](docker-compose.yml), `HEALTHCHECK` del backend parametrizado con `${PORT:-3000}` y reglas de [`.gitignore`](.gitignore) para proteger `.env`, `jenkins/.env`, `reportes/` y `entrega/`.

### Fixed
- Preservación de la barra final del endpoint Webhook en `smee-client` mediante `--target "http://jenkins:8080/github-webhook/?source=smee"` (`26ec680`), evitando la redirección `302 -> GET -> HTTP 405`.
- Eliminación de escapes `\"` incompatibles dentro de bloques Groovy `sh '''...'''` en `Jenkinsfile` (`c727895`).
- Desacople de puertos de Jenkins (`127.0.0.1:8081:8080`) y variables de entorno `BACKEND_PORT`/`JENKINS_BRANCH` (`d7b658c`) para coexistir con `city-explorer-frontend` (`8080`).

### Removed
- Eliminación del archivo legado `.travis.yml` (`34649d1`) al completar la migración de Travis CI hacia GitHub Actions conforme a la retroalimentación docente.

## [1.1.0] - 2026-11-11

### Added
- Persistencia de ciudades en archivo JSON sobre volumen nombrado (`DATA_FILE`, `city-explorer-cities-data`) en el backend (`290563a`).
- Volumen nombrado `city-explorer-nginx-cache` (`/var/cache/nginx`) para operación segura de Nginx sin privilegios (`nginxinc/nginx-unprivileged`) (`dbb87d1`).
- Plantilla [`.env.example`](.env.example) sin secretos para parametrización reproducible de puertos, rutas y límites (`a6031f8`).

### Changed
- Fijación exacta de versiones de imágenes base en Dockerfiles (`node:20.18.1-alpine3.20`, `alpine:3.20.3`, `nginxinc/nginx-unprivileged:1.27.2-alpine3.20`) y cableado de variables de entorno `DEFAULT_CONTINENT` y `MAX_POPULATION` en `docker-compose.yml` (`dbb87d1`).

## [1.0.0] - 2026-11-09

### Added
- API REST en Node.js y Express (`backend/`) con Dockerfile multi-stage Alpine bajo usuario no-root `node` y suite de pruebas unitarias e integración con Jest y Supertest (`12` casos).
- Interfaz web estática (`frontend/`) servida por `nginx-unprivileged` (usuario no-root `nginx`) con proxy inverso `/api` hacia `backend:3000`.
- Orquestación reproducible mediante `docker-compose.yml` sobre red bridge privada `ci-network`, `healthcheck` HTTP y dependencia `service_healthy`.
- Plantillas iniciales de integración continua (`Jenkinsfile`, `.github/workflows/ci.yml` y `.travis.yml`) y documentación inicial en [`README.md`](README.md).

### Fixed
- Eliminación de `npm cache clean --force` redundante en la etapa `deps-prod` del Dockerfile del backend (`6cd590e`).

[Unreleased]: https://github.com/Cristian-CCP/city-explorer/compare/v3.0.0...HEAD
[3.0.0]: https://github.com/Cristian-CCP/city-explorer/compare/v2.0.0...v3.0.0
[2.0.0]: https://github.com/Cristian-CCP/city-explorer/compare/v1.1.0...v2.0.0
[1.1.0]: https://github.com/Cristian-CCP/city-explorer/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Cristian-CCP/city-explorer/releases/tag/v1.0.0
