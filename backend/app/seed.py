"""Crea las tablas y carga datos iniciales si la base esta vacia."""
import logging
import time

from sqlalchemy import select, text
from sqlalchemy.exc import OperationalError

from .config import settings
from .db import Base, SessionLocal, engine
from .models import Equipo, Usuario
from .security import hash_password

log = logging.getLogger("campuslab.seed")

USUARIOS_DEMO = [
    ("estudiante1", "Estudiante Uno"),
    ("estudiante2", "Estudiante Dos"),
]

EQUIPOS_DEMO = [
    ("LAB-001", "Osciloscopio digital 100 MHz", "Electronica", "Osciloscopio de 2 canales con sondas.", "Lab. Electronica", 4),
    ("LAB-002", "Multimetro digital", "Electronica", "Multimetro de banco con puntas de prueba.", "Lab. Electronica", 10),
    ("LAB-003", "Fuente de alimentacion DC", "Electronica", "Fuente regulable 0-30 V / 0-5 A.", "Lab. Electronica", 6),
    ("LAB-004", "Raspberry Pi 4 (kit)", "Computacion", "Placa con fuente, carcasa y microSD.", "Lab. Redes", 8),
    ("LAB-005", "Switch administrable 24 puertos", "Redes", "Switch capa 2 para practicas de VLAN.", "Lab. Redes", 3),
    ("LAB-006", "Router de laboratorio", "Redes", "Router para practicas de enrutamiento.", "Lab. Redes", 5),
    ("LAB-007", "Arduino Uno (kit)", "Computacion", "Placa con protoboard y sensores basicos.", "Lab. Electronica", 12),
    ("LAB-008", "Proyector portatil", "Audiovisual", "Proyector HDMI para exposiciones.", "Coordinacion", 2),
]


def esperar_bd(intentos: int = 30, pausa: float = 2.0) -> None:
    for n in range(1, intentos + 1):
        try:
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
            return
        except OperationalError:
            log.warning("bd_no_disponible intento=%s/%s", n, intentos)
            time.sleep(pausa)
    raise RuntimeError("La base de datos no respondio a tiempo")


def inicializar() -> None:
    esperar_bd()
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        if db.scalar(select(Usuario.id).limit(1)) is None:
            for username, nombre in USUARIOS_DEMO:
                db.add(Usuario(username=username, nombre=nombre, password_hash=hash_password(settings.seed_password)))
            log.info("seed_usuarios cantidad=%s", len(USUARIOS_DEMO))
        if db.scalar(select(Equipo.id).limit(1)) is None:
            for codigo, nombre, categoria, descripcion, laboratorio, stock in EQUIPOS_DEMO:
                db.add(
                    Equipo(
                        codigo=codigo,
                        nombre=nombre,
                        categoria=categoria,
                        descripcion=descripcion,
                        laboratorio=laboratorio,
                        stock_total=stock,
                        stock_disponible=stock,
                    )
                )
            log.info("seed_equipos cantidad=%s", len(EQUIPOS_DEMO))
        db.commit()
