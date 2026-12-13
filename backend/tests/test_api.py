"""Pruebas del backend con SQLite temporal (no requieren Docker).
Ejecutar: docker compose run --rm --no-deps -v ${PWD}/backend/tests:/srv/tests api sh -c "pip install -q pytest==9.2.0 httpx==0.29.0 && python -m pytest -q tests"
"""
import os
import tempfile
import uuid

_tmp = tempfile.mkdtemp()
os.environ["DATABASE_URL"] = f"sqlite:///{_tmp}/test.db"
os.environ["JWT_SECRET"] = "secreto_de_pruebas_con_mas_de_32_caracteres"
os.environ["SEED_PASSWORD"] = "clave_pruebas"

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as c:
        yield c


def _login(client, usuario="estudiante1"):
    r = client.post("/auth/login", json={"username": usuario, "password": "clave_pruebas"})
    assert r.status_code == 200, r.text
    return r.json()


def _auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_login_invalido(client):
    r = client.post("/auth/login", json={"username": "estudiante1", "password": "mala"})
    assert r.status_code == 401
    assert r.json()["codigo"] == "CREDENCIALES_INVALIDAS"


def test_equipos_requiere_token(client):
    r = client.get("/equipos")
    assert r.status_code == 401
    assert r.json()["codigo"] == "NO_AUTORIZADO"


def test_listar_y_detalle(client):
    t = _login(client)
    r = client.get("/equipos", headers=_auth(t))
    assert r.status_code == 200
    equipos = r.json()
    assert len(equipos) == 8
    assert equipos[0]["actualizado_en"].endswith("Z")
    d = client.get(f"/equipos/{equipos[0]['id']}", headers=_auth(t))
    assert d.status_code == 200 and d.json()["codigo"] == equipos[0]["codigo"]
    assert client.get("/equipos/9999", headers=_auth(t)).json()["codigo"] == "NO_ENCONTRADO"


def test_crear_idempotente_y_cancelar(client):
    t = _login(client)
    equipo = client.get("/equipos", headers=_auth(t)).json()[0]
    clave = str(uuid.uuid4())
    h = {**_auth(t), "Idempotency-Key": clave}
    cuerpo = {"equipo_id": equipo["id"], "cantidad": 1, "motivo": "Practica"}

    r1 = client.post("/solicitudes", json=cuerpo, headers=h)
    assert r1.status_code == 201, r1.text
    r2 = client.post("/solicitudes", json=cuerpo, headers=h)
    assert r2.status_code == 200
    assert r1.json()["id"] == r2.json()["id"]

    despues = client.get(f"/equipos/{equipo['id']}", headers=_auth(t)).json()
    assert despues["stock_disponible"] == equipo["stock_disponible"] - 1

    c = client.patch(f"/solicitudes/{r1.json()['id']}/cancelar", headers=_auth(t))
    assert c.status_code == 200 and c.json()["estado"] == "CANCELADA"
    assert client.patch(f"/solicitudes/{r1.json()['id']}/cancelar", headers=_auth(t)).status_code == 409
    final = client.get(f"/equipos/{equipo['id']}", headers=_auth(t)).json()
    assert final["stock_disponible"] == equipo["stock_disponible"]


def test_sin_idempotency_key_y_stock(client):
    t = _login(client)
    equipo = client.get("/equipos", headers=_auth(t)).json()[0]
    r = client.post("/solicitudes", json={"equipo_id": equipo["id"], "cantidad": 1}, headers=_auth(t))
    assert r.status_code == 400 and r.json()["codigo"] == "IDEMPOTENCY_KEY_REQUERIDA"
    h = {**_auth(t), "Idempotency-Key": str(uuid.uuid4())}
    r = client.post("/solicitudes", json={"equipo_id": equipo["id"], "cantidad": 9}, headers=h)
    assert r.status_code == 422 and r.json()["codigo"] == "VALIDACION"


def test_stock_insuficiente(client):
    t = _login(client)
    proyector = [e for e in client.get("/equipos", headers=_auth(t)).json() if e["codigo"] == "LAB-008"][0]
    for _ in range(proyector["stock_disponible"]):
        h = {**_auth(t), "Idempotency-Key": str(uuid.uuid4())}
        assert client.post("/solicitudes", json={"equipo_id": proyector["id"], "cantidad": 1}, headers=h).status_code == 201
    h = {**_auth(t), "Idempotency-Key": str(uuid.uuid4())}
    r = client.post("/solicitudes", json={"equipo_id": proyector["id"], "cantidad": 1}, headers=h)
    assert r.status_code == 409 and r.json()["codigo"] == "STOCK_INSUFICIENTE"


def test_solicitudes_son_por_usuario(client):
    t2 = _login(client, "estudiante2")
    assert client.get("/solicitudes", headers=_auth(t2)).json() == []


def test_refresh_rotacion_y_logout(client):
    t = _login(client)
    r = client.post("/auth/refresh", json={"refresh_token": t["refresh_token"]})
    assert r.status_code == 200
    nuevo = r.json()
    # El refresh viejo ya no sirve (rotacion)
    assert client.post("/auth/refresh", json={"refresh_token": t["refresh_token"]}).status_code == 401
    assert client.post("/auth/logout", json={"refresh_token": nuevo["refresh_token"]}).status_code == 204
    r = client.post("/auth/refresh", json={"refresh_token": nuevo["refresh_token"]})
    assert r.status_code == 401 and r.json()["codigo"] == "REFRESH_INVALIDO"
