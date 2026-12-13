"""Configuracion leida solo de variables de entorno (sin secretos en el codigo)."""
import os
from dataclasses import dataclass


def _obligatoria(nombre: str) -> str:
    valor = os.environ.get(nombre, "").strip()
    if not valor:
        raise RuntimeError(f"Falta la variable de entorno {nombre}")
    return valor


@dataclass(frozen=True)
class Settings:
    database_url: str
    jwt_secret: str
    access_token_minutes: int
    refresh_token_days: int
    seed_password: str
    log_level: str


def cargar() -> Settings:
    secreto = _obligatoria("JWT_SECRET")
    if len(secreto) < 32:
        raise RuntimeError("JWT_SECRET debe tener al menos 32 caracteres")
    return Settings(
        database_url=_obligatoria("DATABASE_URL"),
        jwt_secret=secreto,
        access_token_minutes=int(os.environ.get("ACCESS_TOKEN_MINUTES", "15")),
        refresh_token_days=int(os.environ.get("REFRESH_TOKEN_DAYS", "7")),
        seed_password=_obligatoria("SEED_PASSWORD"),
        log_level=os.environ.get("LOG_LEVEL", "INFO").upper(),
    )


settings = cargar()
