"""GET /equipos y GET /equipos/{id}."""
from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..errors import ApiError
from ..models import Equipo, Usuario
from ..schemas import EquipoOut
from ..security import usuario_actual

router = APIRouter(prefix="/equipos", tags=["equipos"])


@router.get("", response_model=list[EquipoOut])
def listar(db: Session = Depends(get_db), _: Usuario = Depends(usuario_actual)) -> list[Equipo]:
    return list(db.scalars(select(Equipo).order_by(Equipo.codigo)))


@router.get("/{equipo_id}", response_model=EquipoOut)
def detalle(equipo_id: int, db: Session = Depends(get_db), _: Usuario = Depends(usuario_actual)) -> Equipo:
    equipo = db.get(Equipo, equipo_id)
    if equipo is None:
        raise ApiError(404, "NO_ENCONTRADO", "El equipo no existe")
    return equipo
