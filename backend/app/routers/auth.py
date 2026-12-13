"""POST /auth/login, /auth/refresh, /auth/logout."""
import logging
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import settings
from ..db import get_db
from ..errors import ApiError
from ..models import RefreshToken, Usuario
from ..schemas import LoginRequest, RefreshRequest, TokenResponse, UsuarioOut
from ..security import crear_access_token, crear_refresh_token, decodificar, verificar_password

router = APIRouter(prefix="/auth", tags=["auth"])
log = logging.getLogger("campuslab.auth")


def _respuesta(db: Session, usuario: Usuario) -> TokenResponse:
    refresh = crear_refresh_token(db, usuario)
    db.commit()
    return TokenResponse(
        access_token=crear_access_token(usuario),
        refresh_token=refresh,
        expires_in=settings.access_token_minutes * 60,
        usuario=UsuarioOut(id=usuario.id, username=usuario.username, nombre=usuario.nombre),
    )


def _vigente(registro: RefreshToken | None) -> bool:
    if registro is None or registro.revocado:
        return False
    expira = registro.expira_en
    if expira.tzinfo is None:
        expira = expira.replace(tzinfo=timezone.utc)
    return expira > datetime.now(timezone.utc)


@router.post("/login", response_model=TokenResponse)
def login(datos: LoginRequest, db: Session = Depends(get_db)) -> TokenResponse:
    usuario = db.scalar(select(Usuario).where(Usuario.username == datos.username))
    if usuario is None or not verificar_password(datos.password, usuario.password_hash):
        log.info("login_fallido username=%s", datos.username)
        raise ApiError(401, "CREDENCIALES_INVALIDAS", "Usuario o contrasena incorrectos")
    log.info("login_ok usuario_id=%s", usuario.id)
    return _respuesta(db, usuario)


@router.post("/refresh", response_model=TokenResponse)
def refresh(datos: RefreshRequest, db: Session = Depends(get_db)) -> TokenResponse:
    payload = decodificar(datos.refresh_token, "refresh")
    registro = db.get(RefreshToken, payload.get("jti", "")) if payload else None
    if not _vigente(registro):
        raise ApiError(401, "REFRESH_INVALIDO", "La sesion expiro, inicie sesion nuevamente")
    registro.revocado = True  # rotacion: cada refresh token se usa una sola vez
    usuario = db.get(Usuario, registro.usuario_id)
    if usuario is None:
        raise ApiError(401, "REFRESH_INVALIDO", "Usuario inexistente")
    log.info("refresh_ok usuario_id=%s", usuario.id)
    return _respuesta(db, usuario)


@router.post("/logout", status_code=204)
def logout(datos: RefreshRequest, db: Session = Depends(get_db)) -> Response:
    payload = decodificar(datos.refresh_token, "refresh")
    registro = db.get(RefreshToken, payload.get("jti", "")) if payload else None
    if registro is not None and not registro.revocado:
        registro.revocado = True
        db.commit()
        log.info("logout usuario_id=%s", registro.usuario_id)
    return Response(status_code=204)
