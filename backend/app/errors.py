"""Formato unico de error: {"codigo": "...", "mensaje": "..."}."""
import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

log = logging.getLogger("campuslab.errors")


class ApiError(Exception):
    def __init__(self, status: int, codigo: str, mensaje: str):
        self.status = status
        self.codigo = codigo
        self.mensaje = mensaje


def _cuerpo(codigo: str, mensaje: str) -> dict:
    return {"codigo": codigo, "mensaje": mensaje}


def registrar(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def _api_error(_: Request, exc: ApiError):
        headers = {"WWW-Authenticate": "Bearer"} if exc.status == 401 else None
        return JSONResponse(status_code=exc.status, content=_cuerpo(exc.codigo, exc.mensaje), headers=headers)

    @app.exception_handler(RequestValidationError)
    async def _validacion(_: Request, exc: RequestValidationError):
        primero = exc.errors()[0] if exc.errors() else {}
        campo = ".".join(str(p) for p in primero.get("loc", []) if p != "body")
        mensaje = f"Dato invalido en '{campo}': {primero.get('msg', 'invalido')}"
        return JSONResponse(status_code=422, content=_cuerpo("VALIDACION", mensaje))

    @app.exception_handler(StarletteHTTPException)
    async def _http(_: Request, exc: StarletteHTTPException):
        codigo = "NO_ENCONTRADO" if exc.status_code == 404 else f"HTTP_{exc.status_code}"
        return JSONResponse(status_code=exc.status_code, content=_cuerpo(codigo, str(exc.detail)))

    @app.exception_handler(Exception)
    async def _inesperado(_: Request, exc: Exception):
        log.exception("error_no_controlado tipo=%s", type(exc).__name__)
        return JSONResponse(status_code=500, content=_cuerpo("ERROR_INTERNO", "Error interno del servidor"))
