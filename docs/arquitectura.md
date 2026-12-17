# Arquitectura de CampusLab

## 1. Capas de la app (RNF04)

| Capa | Carpeta | Responsabilidad | No hace |
|---|---|---|---|
| Presentación | `mobile/lib/presentation/` | Pantallas, navegación, banners, diálogos | No llama HTTP ni SQL |
| Lógica de aplicación | `mobile/lib/application/app_controller.dart` | Estado de la app, reglas (cancelar solo en línea), disparar sincronización | No conoce SQLite ni JSON |
| Dominio / contratos | `mobile/lib/domain/` | Modelos e interfaces | Sin dependencias de infraestructura |
| Repositorios | `mobile/lib/data/repositories/` | Coordinan fuente local y remota, outbox | No dibujan UI |
| Fuente local | `mobile/lib/data/local/` | SQLite | No usa red |
| Fuente remota | `mobile/lib/data/remote/` | HTTP, sesión, errores tipados | No escribe SQLite |
| Transversal | `mobile/lib/core/` | Config, logs, sesión segura, conectividad | — |

Composición de dependencias: `mobile/lib/app.dart` (`crearControlador`).

## 2. Diagrama de componentes

```mermaid
flowchart LR
  subgraph Presentacion
    L[LoginScreen] --- H[HomeShell]
    H --- C[CatalogoScreen] --- D[DetalleEquipoScreen]
    H --- S[SolicitudesScreen]
    H --- E[EstadoScreen]
  end
  Presentacion --> AC[AppController]
  AC --> AG[[AuthGateway]]
  AC --> CS[[ConnectivityStatus]]
  AC --> ER[[EquiposRepository]]
  AC --> SR[[SolicitudesRepository]]
  AG -.impl.-> AS[AuthService]
  CS -.impl.-> CM[ConnectivityMonitor]
  ER -.impl.-> ERI[EquiposRepositoryImpl]
  SR -.impl.-> SRI[SolicitudesRepositoryImpl]
  ERI --> LS[(SqfliteLocalStore)]
  SRI --> LS
  ERI --> CA[[CampusApi]]
  SRI --> CA
  CA -.impl.-> CAI[CampusApiImpl] --> APIC[ApiClient] --> HTTP((Backend))
  AS --> APIC
  AS --> SS[(SessionStore)]
```

## 3. Flujo: crear solicitud con el servidor caído y recuperación

```mermaid
sequenceDiagram
  participant U as Usuario
  participant UI as DetalleEquipo
  participant R as SolicitudesRepository
  participant DB as SQLite
  participant API as Backend
  U->>UI: Solicitar prestamo
  UI->>R: crear(nueva)
  R->>API: POST /solicitudes (Idempotency-Key K)
  API--xR: conexion rechazada / timeout
  R->>DB: INSERT outbox(K, EN_COLA)
  R-->>UI: encolada (NO confirmada)
  Note over UI: Snackbar naranja "EN COLA - NO confirmada"
  Note over API: Backend vuelve (P10)
  R->>API: POST /solicitudes (misma K)
  API-->>R: 201 (o 200 si ya existia)
  R->>DB: guarda solicitud, borra de outbox
  R->>API: GET /equipos, GET /solicitudes
  R->>DB: reemplazo transaccional + sync_meta
```

## 4. Decisiones

| Decisión | Alternativa descartada | Motivo |
|---|---|---|
| Flutter compilado en Docker | Android Studio en cada PC | 4 PCs Windows; misma versión para todos; mismo Dockerfile en CI |
| `android/` generado con `flutter create` en cada build | Versionar `android/` | Evita desajustes de Gradle/AGP/Kotlin entre versiones de Flutter |
| SQLite (sqflite) sin generación de código | Drift (build_runner) | Menos pasos y menos riesgo de compilación en 4 días |
| ChangeNotifier + ListenableBuilder | Riverpod/Bloc | Sin dependencias extra; suficiente para 5 pantallas |
| `/health` + DNS público | Solo `connectivity_plus` | Tener Wi-Fi no implica Internet, y tener Internet no implica servidor |
| Outbox con Idempotency-Key | Reintentar sin clave | Un timeout puede ocultar una solicitud ya creada |
| Cancelar solo en línea | Encolar cancelaciones | Libera stock real; no se debe mostrar un éxito no confirmado |
| Refresh token rotativo y revocable | Token de larga duración | Permite cerrar sesión en el servidor (RF12) |
| Sin broker de mensajes | RabbitMQ | Un solo servicio de dominio: la asincronía relevante es cliente-servidor |

## 5. Seguridad (RNF07)

- Tokens solo en `flutter_secure_storage`; `android:allowBackup="false"`.
- Contraseñas con bcrypt; `JWT_SECRET` y claves solo en `.env` (fuera del repositorio).
- Logs sin tokens (`AppLog` además oculta cualquier cadena con forma de JWT).
- HTTPS disponible con el perfil `tunel`.
