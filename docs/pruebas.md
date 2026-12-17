# Informe de pruebas — CampusLab

> Plantilla: los resultados se completan con lo que REALMENTE ocurra. No dejar "OK" sin evidencia.

## Entorno de prueba

| Campo | Valor |
|---|---|
| Fecha | completar |
| PC (SO, Docker Desktop) | completar |
| Teléfono (modelo, versión Android) | completar |
| Red | completar (Wi-Fi del PC y teléfono) |
| URL del backend usada en la app | completar |
| Versión / SHA256 de la APK | completar (ver `evidencias\BUILD_apk_*.txt`) |

## Pruebas automáticas

| Prueba | Script | Resultado | Evidencia |
|---|---|---|---|
| API (pytest, 9 casos) | `scripts\test-backend.ps1` | completar | `evidencias\BACKEND_pytest_*.txt` |
| App (analyze + tests unitarios) | `scripts\test-mobile.ps1` | completar | `evidencias\MOBILE_tests_*.txt` |

## Protocolo de supervivencia

| ID | Procedimiento | Resultado esperado | Script | Resultado obtenido | Evidencia | Responsable |
|---|---|---|---|---|---|---|
| P01 | Instalar la APK en Android | Se instala y ejecuta | `p01-instalar-apk.ps1` | completar | `evidencias\P01_*` | C |
| P02 | Autenticarse y consultar datos remotos | Datos reales del servidor | `p02-autenticacion-y-datos.ps1` | completar | `evidencias\P02_*` | A |
| P03 | Activar modo avión | La app reconoce la pérdida de conectividad | `p03-modo-avion.ps1` | completar | `evidencias\P03_*` | C |
| P04 | Cerrar la app y abrirla sin conexión | Interfaz carga sin servidor | `p04-reinicio-sin-conexion.ps1` | completar | `evidencias\P04_*` | C |
| P05 | Navegar datos almacenados | Persisten y se consultan sin Internet | `p05-consulta-offline.ps1` | completar | `evidencias\P05_*` | B |
| P06 | Operación que requiere confirmación remota | No comunica un éxito inexistente | `p06-operacion-remota-offline.ps1` | completar | `evidencias\P06_*` | D |
| P07 | Restablecer conexión y actualizar | Se actualizan los datos locales | `p07-reconexion-y-actualizacion.ps1` | completar | `evidencias\P07_*` | D |
| P08 | Modificar un dato en el servidor y actualizar | Cambio visible y persistido | `p08-modificar-en-servidor.ps1` | completar | `evidencias\P08_*` | A |
| P09 | Detener el backend con Internet activo | Conserva funciones locales y maneja el fallo | `p09-backend-caido.ps1` | completar | `evidencias\P09_*` | A |
| P10 | Restablecer el backend | Recupera la comunicación sin reinstalar | `p10-backend-restablecido.ps1` | completar | `evidencias\P10_*` | A |

## Orden recomendado (una sola sesión, ~30 min)

1. `docker compose up -d --build` → `p01` → `p02` (iniciar sesión en la app, crear 1 solicitud con conexión).
2. `p03` → `p04` → `p05` → `p06` (modo avión activo todo el tiempo).
3. `p07` (desactiva modo avión; la solicitud de P06 pasa a REGISTRADA).
4. `p08` → `p09` → `p10`.

## Observaciones y defectos encontrados

| # | Descripción | Prueba | Estado |
|---|---|---|---|
| 1 | completar | | |
