# Contratos del proyecto CampusLab

Este documento fija los nombres que comparten las 4 partes. **Nadie cambia un contrato sin avisar al equipo**: si cambia, se actualiza aqui, en `docs/api/openapi.yaml` y en `mobile/lib/domain/`.

## 1. API REST (backend <-> app)

Contrato formal: `docs/api/openapi.yaml`. Resumen:

| Metodo | Ruta | Auth | Uso en la app | Sincrono/asincrono |
|---|---|---|---|---|
| GET | `/health` | No | `ConnectivityMonitor` (cada 15 s) | Asincrono (sondeo) |
| POST | `/auth/login` | No | Pantalla Login | Sincrono |
| POST | `/auth/refresh` | No | `ApiClient` al recibir 401 | Sincrono |
| POST | `/auth/logout` | No | Cerrar sesion (si hay red) | Sincrono, mejor esfuerzo |
| GET | `/equipos` | Bearer | Catalogo (refresco en segundo plano) | Asincrono respecto a la UI |
| GET | `/equipos/{id}` | Bearer | Detalle | Asincrono respecto a la UI |
| GET | `/solicitudes` | Bearer | Mis solicitudes | Asincrono respecto a la UI |
| POST | `/solicitudes` + `Idempotency-Key` | Bearer | Solicitar prestamo | Sincrono en linea, outbox si no hay servidor |
| PATCH | `/solicitudes/{id}/cancelar` | Bearer | Cancelar | Solo sincrono (requiere servidor) |

Errores: siempre `{"codigo": "...", "mensaje": "..."}`. Codigos: `CREDENCIALES_INVALIDAS`, `REFRESH_INVALIDO`, `NO_AUTORIZADO`, `NO_ENCONTRADO`, `STOCK_INSUFICIENTE`, `YA_CANCELADA`, `IDEMPOTENCY_KEY_REQUERIDA`, `VALIDACION`, `ERROR_INTERNO`, `BD_NO_DISPONIBLE`.

Campos JSON en `snake_case`. Fechas ISO 8601 UTC.

## 2. Interfaces Dart (`mobile/lib/domain/contracts.dart`)

| Interfaz | Implementa | Usa |
|---|---|---|
| `CampusApi` | C (`data/remote/campus_api_impl.dart`) | B (repositorios) |
| `AuthGateway` | C (`data/remote/auth_service.dart`) | D (controlador) |
| `ConnectivityStatus` | C (`core/net/connectivity_monitor.dart`) | D (banner, sincronizacion) |
| `EquiposRepository` | B (`data/repositories/equipos_repository_impl.dart`) | D |
| `SolicitudesRepository` | B (`data/repositories/solicitudes_repository_impl.dart`) | D |
| `LocalDataCleaner` | B (`data/local/sqflite_local_store.dart`) | D (cerrar sesion) |

Errores remotos: `RemoteFailure(tipo, mensaje, status)` con `TipoFallo`. Los repositorios **no** modifican los datos locales si el refresco falla (RNF08).

## 3. Almacenamiento local

| Donde | Que | Responsable |
|---|---|---|
| SQLite `campuslab.db` | tablas `equipos`, `solicitudes`, `outbox`, `sync_meta` | B |
| Secure storage | `access_token`, `refresh_token`, `usuario_json`, `ultima_auth_en_linea`, `servidor_sesion` | C |
| SharedPreferences | `servidor_url` (ultimo servidor usado; no es secreto) | C |

## 4. Estados de una solicitud

| Estado | Origen | Significado |
|---|---|---|
| `REGISTRADA` | Servidor | Confirmada por el backend |
| `CANCELADA` | Servidor | Cancelada y confirmada por el backend |
| `EN_COLA` | Local (outbox) | Guardada en el telefono, **no confirmada** |
| `RECHAZADA` | Local (outbox) | El servidor la rechazo al sincronizar (p. ej. sin stock) |

## 5. Etiquetas de log (RNF10)

`[AUTH]`, `[NET]`, `[DB]`, `[SYNC]`, `[UI]`. Nunca se registran tokens ni contrasenas.

## 6. Paquete Android

`applicationId = ec.upse.campuslab` (lo usan los scripts `adb` de las pruebas).
