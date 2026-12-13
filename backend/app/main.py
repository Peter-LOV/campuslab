"""Punto de entrada de la API CampusLab."""
import json
import logging
import time
from contextlib import asynccontextmanager
from datetime import datetime, timezone

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from sqlalchemy import text

from . import errors
from .config import settings
from .db import engine
from .routers import auth, equipos, solicitudes
from .schemas import HealthOut
from .seed import inicializar

VERSION = "1.0.0"


class _JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        return json.dumps(
            {
                "ts": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
                "nivel": record.levelname,
                "origen": record.name,
                "msg": record.getMessage(),
            },
            ensure_ascii=False,
        )


def _configurar_logs() -> None:
    manejador = logging.StreamHandler()
    manejador.setFormatter(_JsonFormatter())
    raiz = logging.getLogger()
    raiz.handlers = [manejador]
    raiz.setLevel(settings.log_level)


_configurar_logs()
log = logging.getLogger("campuslab.http")


@asynccontextmanager
async def lifespan(_: FastAPI):
    inicializar()
    log.info("api_iniciada version=%s", VERSION)
    yield


app = FastAPI(title="CampusLab API", version=VERSION, lifespan=lifespan)
errors.registrar(app)
app.include_router(auth.router)
app.include_router(equipos.router)
app.include_router(solicitudes.router)


@app.middleware("http")
async def registrar_peticion(request: Request, call_next):
    inicio = time.perf_counter()
    respuesta = await call_next(request)
    ms = (time.perf_counter() - inicio) * 1000
    # Solo metodo, ruta y estado: nunca cabeceras ni cuerpos (pueden tener tokens).
    log.info("%s %s -> %s (%.1f ms)", request.method, request.url.path, respuesta.status_code, ms)
    return respuesta


@app.get("/health", response_model=HealthOut, tags=["salud"])
def health():
    try:
        with engine.connect() as conn:
            conn.execute(text("SELECT 1"))
    except Exception:  # noqa: BLE001 - cualquier fallo de BD = servicio no disponible
        log.warning("health_bd_no_disponible")
        return JSONResponse(status_code=503, content={"codigo": "BD_NO_DISPONIBLE", "mensaje": "Base de datos no disponible"})
    return HealthOut(status="ok", servicio="campuslab-api", version=VERSION, hora=datetime.now(timezone.utc))
