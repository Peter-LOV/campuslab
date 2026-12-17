# Informe de pruebas — CampusLab

> Plantilla: los resultados se completan con lo que REALMENTE ocurra. No dejar "OK" sin evidencia.

## Entorno de prueba

| Campo | Valor |
|---|---|
| Fecha | 17/12/2026 |
| PC (SO, Docker Desktop) | Windows 11, Docker 29.10.1 (Docker Desktop) |
| Teléfono (modelo, versión Android) | Xiaomi Redmi Note 12 Pro+ (22101316UG), HyperOS, Android 14 |
| Red | Misma red Wi-Fi local para el PC y el teléfono (192.168.100.0/24) |
| URL del backend usada en la app | `http://192.168.100.108:8000` |
| Versión / SHA256 de la APK | v1.0.0 (50.6 MB) — SHA256 `6DE0B9E25740B313634969B476CA7A42A59672DA7735227F8280EB0EC89D11C8` (`evidencias\BUILD_apk_20261217_012506.txt`) |

## Pruebas automáticas

| Prueba | Script | Resultado | Evidencia |
|---|---|---|---|
| API (pytest, 9 casos) | `scripts\test-backend.ps1` | completar | `evidencias\BACKEND_pytest_*.txt` |
| App (analyze + tests unitarios) | `scripts\test-mobile.ps1` | OK: `flutter analyze` sin errores (4 avisos de estilo tipo *info*) y 16/16 pruebas superadas (`All tests passed!`) | `evidencias\MOBILE_tests_20261217_011755.txt` |

## Protocolo de supervivencia

| ID | Procedimiento | Resultado esperado | Script | Resultado obtenido | Evidencia | Responsable |
|---|---|---|---|---|---|---|
| P01 | Instalar la APK en Android | Se instala y ejecuta | `p01-instalar-apk.ps1` | OK: `adb install` → `Success`; versión 1.0.0 instalada y app en ejecución (pid 16431). El login muestra el servidor `http://192.168.100.108:8000` y, tras iniciar sesión, el catálogo carga 8 equipos reales del servidor | `evidencias\P01_20261217_020703.txt` / `.png` | C |
| P02 | Autenticarse y consultar datos remotos | Datos reales del servidor | `p02-autenticacion-y-datos.ps1` | completar | `evidencias\P02_*` | A |
| P03 | Activar modo avión | La app reconoce la pérdida de conectividad | `p03-modo-avion.ps1` | OK: con modo avión activo aparece el banner naranja "Sin conexion a Internet. Mostrando datos guardados." con botón Reintentar; el catálogo sigue visible con la última actualización 17/12/2026 02:09:53 | `evidencias\P03_20261217_021503.txt` / `.png` | C |
| P04 | Cerrar la app y abrirla sin conexión | Interfaz carga sin servidor | `p04-reinicio-sin-conexion.ps1` | OK: tras `force-stop` el proceso queda cerrado; al reabrir en modo avión la app entra directo al Catálogo con los datos guardados y el banner de sin conexión, sin pedir login ni mostrar pantalla en blanco | `evidencias\P04_20261217_021601.txt` / `.png` / `_logcat.txt` | C |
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
| 1 | En Windows PowerShell 5.1, la primera línea de `docker build` aparece como `NativeCommandError` porque Docker escribe su progreso por stderr. Es solo visual: la compilación continúa y termina bien. | test-mobile / build-apk | Sin impacto |
| 2 | La primera compilación de la APK salió sin puerto (`API_BASE_URL=http://192.168.100.108`) por un error en el `.env`. Se corrigió a `http://192.168.100.108:8000` y se recompiló. | build-apk | Resuelto |
| 3 | En Xiaomi HyperOS hay que activar "Instalar vía USB" en Opciones de desarrollador (requiere cuenta Xiaomi) y aceptar en el teléfono el aviso de instalación, que tiene un límite de unos 10 s. | P01 | Resuelto |
| 4 | El workflow `release-apk` compila con `http://10.0.2.2:8000` (solo válido en emulador) si no se define la variable `API_BASE_URL` en GitHub. Se desactivó y el release v1.0.0 se publicó a mano con la APK probada (mismo SHA256). | Release | Resuelto |
| 5 | La IP del backend depende de la red local. Un teléfono en otra red recibe "Servidor no disponible. Mostrando datos guardados." (la app distingue este caso de la falta de Internet). Se cambia en el campo Servidor del login sin recompilar, o se usa el perfil `tunel` (HTTPS público). | P01–P10 | Limitación documentada |
| 6 | En P03, el logcat filtrado por la etiqueta `flutter` salió vacío; la evidencia de P03 se basa en la captura de pantalla y el registro del script. En P04 el logcat sí registró el arranque. | P03 | Sin impacto |