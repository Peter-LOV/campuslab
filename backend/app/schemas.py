"""Esquemas Pydantic = contrato JSON (docs/api/openapi.yaml)."""
from datetime import datetime, timezone

from pydantic import BaseModel, Field, field_validator


def _utc(v: datetime) -> datetime:
    # SQLite devuelve fechas sin zona; PostgreSQL con zona. Siempre se responde en UTC.
    return v.replace(tzinfo=timezone.utc) if v.tzinfo is None else v.astimezone(timezone.utc)


class LoginRequest(BaseModel):
    username: str = Field(min_length=3, max_length=50)
    password: str = Field(min_length=1, max_length=72)


class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10)


class UsuarioOut(BaseModel):
    id: int
    username: str
    nombre: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    usuario: UsuarioOut


class EquipoOut(BaseModel):
    id: int
    codigo: str
    nombre: str
    categoria: str
    descripcion: str
    laboratorio: str
    stock_total: int
    stock_disponible: int
    actualizado_en: datetime

    @field_validator("actualizado_en")
    @classmethod
    def _en_utc(cls, v: datetime) -> datetime:
        return _utc(v)


class NuevaSolicitud(BaseModel):
    equipo_id: int = Field(gt=0)
    cantidad: int = Field(ge=1, le=5)
    motivo: str = Field(default="", max_length=200)


class SolicitudOut(BaseModel):
    id: int
    idempotency_key: str
    equipo_id: int
    equipo_nombre: str
    cantidad: int
    motivo: str
    estado: str
    creado_en: datetime
    actualizado_en: datetime

    @field_validator("creado_en", "actualizado_en")
    @classmethod
    def _en_utc(cls, v: datetime) -> datetime:
        return _utc(v)


class HealthOut(BaseModel):
    status: str
    servicio: str
    version: str
    hora: datetime
