# CampusLab — Préstamo de equipos de laboratorio (Offline First)

Aplicación móvil Android (Flutter) para consultar el catálogo de equipos de laboratorio y solicitar préstamos. Sigue siendo útil **sin Internet** y **con el servidor caído**: arranca, navega y muestra datos guardados; las solicitudes hechas sin servidor quedan **EN COLA (no confirmadas)** y se envían solas al reconectar.

Reto *Beyond the Browser* — Sistemas Distribuidos y Cloud Computing.

| | |
|---|---|
| **Integrantes** | completar (A: Backend) · completar (B: Persistencia) · completar (C: Red y distribución) · completar (D: Interfaz e integración) |
| **APK** | completar: enlace a GitHub Releases v1.0.0 |
| **Video** | completar: enlace público al video |
| **Ruta tecnológica** | Ruta A — Flutter (Dart) |

## 1. Tecnologías y justificación

| Capa | Tecnología | Versión | Por qué |
|---|---|---|---|
| App móvil | Flutter / Dart | 3.47.7 (imagen `ghcr.io/gmeligio/flutter-android:3.47.7`) | Compila a código nativo (sin WebView, cumple RNF11); una sola base de código; la APK se compila **dentro de Docker** sin instalar Android Studio |
| Persistencia local | sqflite (SQLite) | ^2.4.5 | Base relacional real en el dispositivo, transacciones para no corromper datos (RNF08) |
| Credenciales | flutter_secure_storage | ^11.2.0 | Tokens cifrados con Android Keystore (RNF07) |
| Conectividad | connectivity_plus + `GET /health` | ^7.3.2 | Distingue "sin red" de "servidor no disponible" |
| HTTP | http | ^1.6.0 | Cliente simple con timeouts finitos |
| Backend | FastAPI + Uvicorn | 0.168.0 / 0.56.0 | API REST tipada; contrato OpenAPI |
| ORM / BD | SQLAlchemy + PostgreSQL | 2.1.10 / 16 | Bloqueo de fila (`FOR UPDATE`) para stock consistente |
| Seguridad | PyJWT + bcrypt | 2.15.1 / 5.1.0 | Access token 15 min + refresh token rotativo 7 días, revocable |
| Infraestructura | Docker Compose v2 | — | `docker compose up -d --build` levanta BD + API con healthchecks |
| HTTPS público (opcional) | cloudflared | 2026.12.0 | Túnel temporal `https://*.trycloudflare.com` sin cuenta |

**Portabilidad (RNF09):** el objetivo obligatorio es Android. Flutter admite web, Windows, Linux, macOS e iOS, pero en este proyecto **no se compilaron**: `flutter_secure_storage` y `sqflite` requieren ajustes por plataforma (en web, sqflite no funciona sin `sqflite_common_ffi_web`), y Windows/iOS requieren Visual Studio/Xcode fuera de Docker.

## 2. Arquitectura

```mermaid
flowchart TB
  subgraph APP["App Flutter (APK)"]
    direction TB
    UI["Presentacion<br/>Login, Catalogo, Detalle, Mis solicitudes, Estado"]
    CTRL["Logica de aplicacion<br/>AppController"]
    REPO["Repositorios<br/>cache-first + outbox"]
    LOCAL[("SQLite<br/>equipos, solicitudes, outbox, sync_meta")]
    REMOTE["ApiClient<br/>timeouts, refresh, errores tipados"]
    MON["ConnectivityMonitor<br/>red + /health cada 15 s"]
    SEC[("Secure storage<br/>tokens")]
    UI --> CTRL --> REPO
    REPO --> LOCAL
    REPO --> REMOTE
    MON --> CTRL
    REMOTE --- SEC
  end
  REMOTE -- "HTTP/HTTPS + JSON (OpenAPI)" --> API
  subgraph SRV["Docker Compose (PC del equipo)"]
    API["FastAPI :8000<br/>auth, equipos, solicitudes"]
    DB[("PostgreSQL 16")]
    TUN["cloudflared (perfil tunel)"]
    API --> DB
    TUN -.-> API
  end
```

### Síncrono vs. asíncrono

| Interacción | Tipo | Motivo |
|---|---|---|
| Login / refresh | Síncrono | La identidad la confirma el servidor |
| Lecturas | Asíncronas respecto a la UI | La UI lee SQLite al instante; el servidor solo refresca la cache |
| Crear solicitud | Síncrono en línea / **outbox** sin servidor | `Idempotency-Key` evita duplicados al reenviar |
| Cancelar solicitud | Solo síncrono | Libera stock: un éxito local sería falso (RF11) |
| Salud | Asíncrono (sondeo 15 s + eventos de red) | Detectar caída del backend con Internet activo |

Detalle de capas y decisiones: [`docs/arquitectura.md`](docs/arquitectura.md). Contratos: [`docs/contratos.md`](docs/contratos.md) y [`docs/api/openapi.yaml`](docs/api/openapi.yaml).

## 3. Requisitos

- Windows 10/11, PowerShell 5.1, **Docker Desktop** (Compose v2), **Git**.
- Para instalar en el teléfono y correr las pruebas: Android 7+ (minSdk 24) con **depuración USB**, y **adb** ("SDK Platform-Tools for Windows", descomprimido en `C:\platform-tools`):
  ```powershell
  $env:Path += ";C:\platform-tools"
  adb devices
  ```
- PC y teléfono en la **misma red Wi-Fi** (perfil de red "Privada" en Windows).

## 4. Puesta en marcha del backend

```powershell
git clone https://github.com/completar/campuslab.git
cd campuslab
Copy-Item .env.example .env
notepad .env                       # cambia POSTGRES_PASSWORD, JWT_SECRET (32+ caracteres), SEED_PASSWORD, API_BASE_URL
.\scripts\00-verificar-entorno.ps1
docker compose up -d --build
docker compose ps                  # db y api deben estar "healthy"
Invoke-RestMethod http://localhost:8000/health
```

Usuarios de demostración creados al primer arranque: `estudiante1` y `estudiante2`, con la clave `SEED_PASSWORD` del `.env`.

Abrir el puerto en el firewall y ver la IP del PC (PowerShell **como administrador**): `.\scripts\00-red-y-firewall.ps1`.

HTTPS público opcional: `docker compose --profile tunel up -d tunel` y luego `docker compose logs tunel` para ver la URL `https://...trycloudflare.com` (se escribe en el campo **Servidor** del login).

## 5. Compilar la APK

```powershell
.\scripts\test-mobile.ps1          # flutter analyze + flutter test en Docker
.\scripts\build-apk.ps1            # genera dist\campuslab.apk (usa API_BASE_URL del .env)
```

La primera compilación descarga ~2-3 GB y tarda 10-20 min. La URL del servidor compilada es solo el valor por defecto: se puede cambiar en la pantalla de login.

**Release:** `git tag v1.0.0; git push origin v1.0.0` ejecuta `.github/workflows/release-apk.yml`, que compila y publica `campuslab.apk` en GitHub Releases. También se puede subir a mano la APK de `dist\` desde la web de GitHub (Releases → Draft a new release).

## 6. Persistencia local

| Dato | Dónde | Detalle |
|---|---|---|
| Catálogo | SQLite `equipos` | Se reemplaza completo en **una transacción** al refrescar |
| Solicitudes confirmadas | SQLite `solicitudes` | Solo datos devueltos por el servidor |
| Operaciones pendientes | SQLite `outbox` | `clave` (Idempotency-Key), `estado` EN_COLA/RECHAZADA, `intentos`, `ultimo_error` |
| Última actualización | SQLite `sync_meta` | Fecha de la última respuesta exitosa por recurso (RF10) |
| Tokens y usuario | Secure storage | Nunca en SQLite ni en logs |
| Último servidor y propietario de los datos | SharedPreferences | No son secretos |

## 7. Estrategia offline

1. **Arranque local (Nivel 1, RF06):** `main()` abre SQLite y lee la sesión del almacenamiento seguro; no hace peticiones. Una sesión es válida offline hasta **7 días** desde la última autenticación en línea.
2. **Lectura offline (Nivel 2, RF07):** todas las pantallas leen de SQLite; el servidor solo actualiza la cache (TTL 60 s, *pull-to-refresh* y botón "Sincronizar ahora").
3. **Escritura offline (Nivel 3, opcional implementado):** crear solicitud sin servidor → `outbox` como **EN COLA - no confirmada**. Al volver la conexión se envía con la misma `Idempotency-Key`; si el servidor la rechaza (sin stock) queda **RECHAZADA** con el motivo.
4. **Degradación controlada (RF11):** cancelar exige servidor; sin él se muestra "Requiere conexión. No se realizó ningún cambio".
5. **Cierre de sesión (RF12):** revoca el refresh token (si hay servidor), borra tokens y **vacía SQLite**. Si inicia sesión otro usuario, los datos del anterior se eliminan antes de cargar los nuevos.

## 8. Manejo de errores y recuperación

| Situación | Detección | Comportamiento |
|---|---|---|
| Modo avión | `connectivity_plus` = none | Banner naranja "Sin conexión a Internet" |
| Backend caído con Internet | `/health` falla + DNS público responde | Banner rojo "Servidor no disponible" |
| Timeout | 8 s por petición, 4 s `/health` | Error tipado, sin cargas infinitas |
| Respuesta inválida (no JSON / campos erróneos) | `FormatException`/`TypeError` | `respuestaInvalida`, la cache no se toca |
| 401 | Interceptor | Un único refresh y reintento; si falla, vuelve al login conservando datos del mismo usuario |
| 5xx / BD caída | API responde 503 `BD_NO_DISPONIBLE` | Igual que servidor no disponible |
| Recuperación | Cambio de red o sondeo `/health` OK | Envía la cola y refresca datos sin reinstalar |

Observabilidad (RNF10): logs con etiquetas `[AUTH] [NET] [DB] [SYNC] [UI]` visibles en `adb logcat -s flutter` y en la pantalla **Estado**; la API escribe logs JSON (`docker compose logs api`). No se registran tokens ni contraseñas.

## 9. Pruebas

| Script | Prueba |
|---|---|
| `scripts\test-backend.ps1` | 9 pruebas automáticas de la API |
| `scripts\test-mobile.ps1` | `flutter analyze` + pruebas unitarias de repositorios y cliente HTTP |
| `scripts\p01-...ps1` … `scripts\p10-...ps1` | Protocolo de supervivencia P01–P10 (guardan salida y capturas en `evidencias\`) |

Resultados: [`docs/pruebas.md`](docs/pruebas.md) — completar con los resultados reales.

## 10. Limitaciones conocidas

- HTTP sin cifrar permitido en la APK porque el backend corre en la red local con IP (`network_security_config.xml`). Para uso público se usa el túnel HTTPS.
- La APK se firma con la clave de depuración que genera Flutter (suficiente para instalar; no apta para tiendas).
- La carpeta `mobile/android/` se genera en cada compilación con `flutter create` (misma versión de Flutter) y no se versiona; los ajustes de Android están en `docker/apk/`.
- Cerrar sesión con operaciones en cola las descarta (se advierte al usuario).
- Conflictos: gana el servidor (stock); no hay edición concurrente de un mismo registro.
- No se usa WebSocket ni notificaciones push.
- completar: limitaciones encontradas en las pruebas reales.

## 11. Estructura

```
campuslab/
├── backend/            API FastAPI (Parte A)
├── mobile/             App Flutter (Partes B, C, D)
├── docker/apk/         Compilación de la APK en Docker (Parte C)
├── docs/               Arquitectura, contratos, OpenAPI, pruebas
├── http/               Colección de solicitudes .http
├── scripts/            PowerShell: entorno, build, pruebas P01–P10
├── evidencias/         Salidas y capturas de las pruebas
├── .github/workflows/  Release de la APK
├── docker-compose.yml
└── .env.example
```
