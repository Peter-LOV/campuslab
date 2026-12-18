# Ingeniería bajo restricciones reales — Temática 02: Offline-First

Prueba de concepto: **CampusLab** (este repositorio). Este documento resume la decisión y enlaza cada experimento con su script y su evidencia.

## 1. Escenario

Una universidad pública presta osciloscopios, kits Arduino/Raspberry, switches y otros equipos a sus estudiantes. Hoy el préstamo se hace en papel. Los laboratorios están en un edificio con Wi-Fi inestable e Internet intermitente, y no hay presupuesto para servicios en la nube con mensualidad.

| Necesidad | Restricción |
|---|---|
| Consultar disponibilidad y estado de mis solicitudes aunque no haya red | Internet intermitente dentro del laboratorio |
| Registrar una solicitud cuando se cae la conexión, sin perderla | Costo mensual: 0 (sin nube de pago) |
| No prestar más unidades de las que existen | Servidor: un PC existente del laboratorio, sin garantía de buen hardware |
| Instalar la app sin tienda de aplicaciones | Datos de estudiantes dentro de la institución |

**Preguntas antes de elegir** (y supuesto usado): cuántos usuarios simultáneos (supuesto: menos de 50); qué falla más, Internet o la red local (supuesto: ambos); qué operaciones pueden esperar confirmación (crear sí, cancelar no); qué teléfonos usan (supuesto: Android); quién mantiene el servidor (técnico del laboratorio, sin experiencia en nube).

## 2. Alternativas

| Alternativa | Offline | Costo mensual | Seguridad y datos | Mantenimiento | Dependencia de terceros | Crecimiento | Riesgo principal |
|---|---|---|---|---|---|---|---|
| A. Web tradicional en hosting gratuito | No | 0 con cuotas del plan gratuito | Datos en un proveedor externo | Bajo (lo gestiona el proveedor) | Alta | Limitado por las cuotas; pagar al crecer | Sin Internet no hay sistema |
| B. PWA (Service Worker + IndexedDB) + servidor local | Sí, con límites del navegador | 0 | Datos en la institución; el navegador puede borrarlos | Medio | Baja | Fácil de distribuir (solo un enlace) | Almacenamiento borrable; instalación menos clara |
| C. App nativa Flutter offline-first + servidor en PC propio (Docker) | Sí | 0 (hardware existente) | Datos en la institución; tokens en almacenamiento seguro | Medio-alto (técnico local, respaldos) | Baja | Limitado por un solo PC | Un solo PC servidor |
| D. Base de datos en la nube con modo offline (BaaS) | Sí | 0 hasta la cuota gratuita | Datos fuera de la institución | Bajo | Alta | Bueno, pero con costo al pasar la cuota | Sin Internet no sincroniza ni en la red local |

**Decisión inicial: C.** Es la única que funciona sin Internet **y** sin la red local, con costo mensual cero y los datos dentro de la institución.

## 3. Experimentos

| ID | Pregunta que responde | Situación | Script | Evidencia | Resultado |
|---|---|---|---|---|---|
| E1 | ¿Arranca y se consulta sin red? | Normal sin red | `p03`, `p04`, `p05` | `evidencias/P03_*`, `P04_*`, `P05_*` | completar |
| E2 | ¿Se registra sin red sin mentir al usuario? | Normal sin red | `p06`, `p07` | `evidencias/P06_*`, `P07_*` | completar |
| E3 | ¿Qué pasa si hay Internet pero el servidor cae? | **Adversa** | `p09`, `p10` | `evidencias/P09_*`, `P10_*` | completar |
| E4 | Dos usuarios piden la última unidad y uno estaba sin red | **Adversa** | `r1-conflicto-stock.ps1` | `evidencias/R1_*` | completar |
| E5 | ¿Los reintentos por red inestable duplican solicitudes? | Red inestable | `r2-reintentos-idempotencia.ps1` | `evidencias/R2_*` | completar |
| E6 | ¿Sirve un PC antiguo como servidor? | **Adversa** (64 MB) | `r3-recursos-limitados.ps1` | `evidencias/R3_*` (.txt y .csv) | completar |

## 4. Limitaciones identificadas

- E4: un usuario sin conexión no sabe que el stock cambió; su solicitud se rechaza al reconectar (gana el servidor).
- Un solo PC servidor: si se apaga, solo funcionan las lecturas locales y la cola (E3).
- La API arranca con un solo proceso: con varios procesos a la vez, la creación inicial de tablas y datos choca. Escalar requiere separar esa inicialización.
- Solo Android; cancelar no funciona sin conexión, por diseño.
- completar con lo observado en E1–E6.

## 5. Decisión final

completar después de los experimentos: qué se mantiene, qué se modifica y qué queda por investigar.
