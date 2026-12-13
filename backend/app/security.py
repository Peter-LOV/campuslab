"""Contrasenas (bcrypt) y tokens JWT (access + refresh con rotacion)."""
import secrets
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt
from fastapi import Depends, Request
from sqlalchemy.orm import Session

from .config import settings
from .db import get_db
from .errors import ApiError
from .models import RefreshToken, Usuario

ALGORITMO = "HS256"


def hash_password(clave: str) -> str:
    return bcrypt.hashpw(clave.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def verificar_password(clave: str, hash_guardado: str) -> bool:
    try:
        return bcrypt.checkpw(clave.encode("utf-8"), hash_guardado.encode("utf-8"))
    except ValueError:
        return False


def _ahora() -> datetime:
    return datetime.now(timezone.utc)


def crear_access_token(usuario: Usuario) -> str:
    exp = _ahora() + timedelta(minutes=settings.access_token_minutes)
    payload = {"sub": str(usuario.id), "username": usuario.username, "tipo": "access", "exp": exp}
    return jwt.encode(payload, settings.jwt_secret, algorithm=ALGORITMO)


def crear_refresh_token(db: Session, usuario: Usuario) -> str:
    jti = secrets.token_hex(16)
    exp = _ahora() + timedelta(days=settings.refresh_token_days)
    db.add(RefreshToken(jti=jti, usuario_id=usuario.id, expira_en=exp, revocado=False))
    payload = {"sub": str(usuario.id), "tipo": "refresh", "jti": jti, "exp": exp}
    return jwt.encode(payload, settings.jwt_secret, algorithm=ALGORITMO)


def decodificar(token: str, tipo: str) -> dict:
    try:
        datos = jwt.decode(token, settings.jwt_secret, algorithms=[ALGORITMO])
    except jwt.PyJWTError:
        return {}
    return datos if datos.get("tipo") == tipo else {}


def usuario_actual(request: Request, db: Session = Depends(get_db)) -> Usuario:
    cabecera = request.headers.get("Authorization", "")
    if not cabecera.lower().startswith("bearer "):
        raise ApiError(401, "NO_AUTORIZADO", "Falta el token de acceso")
    datos = decodificar(cabecera[7:].strip(), "access")
    if not datos:
        raise ApiError(401, "NO_AUTORIZADO", "Token de acceso invalido o expirado")
    usuario = db.get(Usuario, int(datos["sub"]))
    if usuario is None:
        raise ApiError(401, "NO_AUTORIZADO", "Usuario inexistente")
    return usuario
