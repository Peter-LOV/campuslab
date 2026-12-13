"""Solicitudes de prestamo: listar, crear (idempotente) y cancelar."""
import logging

from fastapi import APIRouter, Depends, Header, Response
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..db import get_db
from ..errors import ApiError
from ..models import Equipo, Solicitud, Usuario
from ..schemas import NuevaSolicitud, SolicitudOut
from ..security import usuario_actual

router = APIRouter(prefix="/solicitudes", tags=["solicitudes"])
log = logging.getLogger("campuslab.solicitudes")


def _salida(s: Solicitud) -> SolicitudOut:
    return SolicitudOut(
        id=s.id,
        idempotency_key=s.idempotency_key,
        equipo_id=s.equipo_id,
        equipo_nombre=s.equipo.nombre,
        cantidad=s.cantidad,
        motivo=s.motivo,
        estado=s.estado,
        creado_en=s.creado_en,
        actualizado_en=s.actualizado_en,
    )


def _existente(db: Session, usuario_id: int, clave: str) -> Solicitud | None:
    return db.scalar(
        select(Solicitud).where(Solicitud.usuario_id == usuario_id, Solicitud.idempotency_key == clave)
    )


@router.get("", response_model=list[SolicitudOut])
def listar(db: Session = Depends(get_db), usuario: Usuario = Depends(usuario_actual)) -> list[SolicitudOut]:
    filas = db.scalars(
        select(Solicitud).where(Solicitud.usuario_id == usuario.id).order_by(Solicitud.creado_en.desc())
    )
    return [_salida(s) for s in filas]


@router.post("", response_model=SolicitudOut, status_code=201)
def crear(
    datos: NuevaSolicitud,
    response: Response,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    db: Session = Depends(get_db),
    usuario: Usuario = Depends(usuario_actual),
) -> SolicitudOut:
    clave = (idempotency_key or "").strip()
    if not 8 <= len(clave) <= 64:
        raise ApiError(400, "IDEMPOTENCY_KEY_REQUERIDA", "Falta la cabecera Idempotency-Key (8 a 64 caracteres)")

    previa = _existente(db, usuario.id, clave)
    if previa is not None:
        log.info("solicitud_repetida id=%s usuario_id=%s", previa.id, usuario.id)
        response.status_code = 200
        return _salida(previa)

    # Bloquea la fila del equipo para que dos solicitudes simultaneas no dejen stock negativo.
    equipo = db.scalar(select(Equipo).where(Equipo.id == datos.equipo_id).with_for_update())
    if equipo is None:
        raise ApiError(404, "NO_ENCONTRADO", "El equipo no existe")
    if equipo.stock_disponible < datos.cantidad:
        raise ApiError(409, "STOCK_INSUFICIENTE", f"Solo hay {equipo.stock_disponible} unidad(es) disponibles")

    equipo.stock_disponible -= datos.cantidad
    nueva = Solicitud(
        usuario_id=usuario.id,
        equipo_id=equipo.id,
        cantidad=datos.cantidad,
        motivo=datos.motivo,
        estado="REGISTRADA",
        idempotency_key=clave,
    )
    db.add(nueva)
    try:
        db.commit()
    except IntegrityError:
        # Otra peticion con la misma clave gano la carrera: se devuelve la original.
        db.rollback()
        previa = _existente(db, usuario.id, clave)
        if previa is None:
            raise
        response.status_code = 200
        return _salida(previa)
    db.refresh(nueva)
    log.info("solicitud_creada id=%s equipo_id=%s cantidad=%s", nueva.id, equipo.id, nueva.cantidad)
    return _salida(nueva)


@router.patch("/{solicitud_id}/cancelar", response_model=SolicitudOut)
def cancelar(
    solicitud_id: int, db: Session = Depends(get_db), usuario: Usuario = Depends(usuario_actual)
) -> SolicitudOut:
    solicitud = db.get(Solicitud, solicitud_id)
    if solicitud is None or solicitud.usuario_id != usuario.id:
        raise ApiError(404, "NO_ENCONTRADO", "La solicitud no existe")
    if solicitud.estado == "CANCELADA":
        raise ApiError(409, "YA_CANCELADA", "La solicitud ya estaba cancelada")
    equipo = db.scalar(select(Equipo).where(Equipo.id == solicitud.equipo_id).with_for_update())
    equipo.stock_disponible = min(equipo.stock_total, equipo.stock_disponible + solicitud.cantidad)
    solicitud.estado = "CANCELADA"
    db.commit()
    db.refresh(solicitud)
    log.info("solicitud_cancelada id=%s", solicitud.id)
    return _salida(solicitud)
