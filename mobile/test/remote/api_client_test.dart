import 'dart:convert';
import 'dart:io';

import 'package:campuslab/core/session/session_store.dart';
import 'package:campuslab/data/remote/api_client.dart';
import 'package:campuslab/data/remote/campus_api_impl.dart';
import 'package:campuslab/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemTokens implements TokenStore {
  String? access = 'a1';
  String? refresh = 'r1';
  bool expirada = false;

  @override
  Future<String?> accessToken() async => access;
  @override
  Future<String?> refreshToken() async => refresh;
  @override
  Future<void> guardarTokens(String a, String r) async {
    access = a;
    refresh = r;
  }

  @override
  Future<void> alExpirarSesion() async {
    access = null;
    refresh = null;
    expirada = true;
  }
}

http.Response _json(Object o, int s) =>
    http.Response(jsonEncode(o), s, headers: {'content-type': 'application/json'});

void main() {
  late MemTokens tokens;
  setUp(() => tokens = MemTokens());

  ApiClient cliente(MockClient m, {bool internet = true}) =>
      ApiClient(m, tokens, () => 'http://srv', hayInternet: () async => internet, timeout: const Duration(milliseconds: 300));

  test('mapea 409 con codigo del servidor', () async {
    final api = cliente(MockClient((_) async => _json({'codigo': 'STOCK_INSUFICIENTE', 'mensaje': 'Solo hay 0'}, 409)));
    try {
      await api.get('/equipos');
      fail('debio lanzar');
    } on RemoteFailure catch (f) {
      expect(f.tipo, TipoFallo.conflicto);
      expect(f.codigo, 'STOCK_INSUFICIENTE');
    }
  });

  test('socket cerrado con Internet = servidor no disponible; sin Internet = sin red', () async {
    final m = MockClient((_) async => throw const SocketException('Connection refused'));
    await expectLater(cliente(m).get('/x'),
        throwsA(isA<RemoteFailure>().having((f) => f.tipo, 'tipo', TipoFallo.servidorNoDisponible)));
    await expectLater(cliente(m, internet: false).get('/x'),
        throwsA(isA<RemoteFailure>().having((f) => f.tipo, 'tipo', TipoFallo.sinRed)));
  });

  test('timeout finito', () async {
    final m = MockClient((_) => Future.delayed(const Duration(seconds: 2), () => _json([], 200)));
    await expectLater(cliente(m).get('/x'),
        throwsA(isA<RemoteFailure>().having((f) => f.tipo, 'tipo', TipoFallo.tiempoAgotado)));
  });

  test('401 renueva el token una vez y reintenta', () async {
    var llamadas = 0;
    final m = MockClient((req) async {
      if (req.url.path == '/auth/refresh') return _json({'access_token': 'a2', 'refresh_token': 'r2'}, 200);
      llamadas++;
      return req.headers['Authorization'] == 'Bearer a2' ? _json([], 200) : _json({'codigo': 'NO_AUTORIZADO', 'mensaje': 'x'}, 401);
    });
    expect(await cliente(m).get('/equipos'), isEmpty);
    expect(llamadas, 2);
    expect(tokens.refresh, 'r2');
  });

  test('refresh rechazado = sesion expirada y tokens borrados', () async {
    final m = MockClient((req) async => _json({'codigo': 'REFRESH_INVALIDO', 'mensaje': 'x'}, 401));
    await expectLater(cliente(m).get('/equipos'),
        throwsA(isA<RemoteFailure>().having((f) => f.tipo, 'tipo', TipoFallo.sesionExpirada)));
    expect(tokens.expirada, isTrue);
  });

  test('JSON con formato inesperado = respuestaInvalida', () async {
    final api = CampusApiImpl(cliente(MockClient((_) async => _json({'no': 'lista'}, 200))));
    await expectLater(api.listarEquipos(),
        throwsA(isA<RemoteFailure>().having((f) => f.tipo, 'tipo', TipoFallo.respuestaInvalida)));
  });

  test('envia Idempotency-Key al crear', () async {
    String? clave;
    final api = CampusApiImpl(cliente(MockClient((req) async {
      clave = req.headers['Idempotency-Key'];
      return _json({
        'id': 1, 'idempotency_key': clave, 'equipo_id': 1, 'equipo_nombre': 'E', 'cantidad': 1,
        'motivo': '', 'estado': 'REGISTRADA', 'creado_en': '2026-01-01T00:00:00Z', 'actualizado_en': '2026-01-01T00:00:00Z',
      }, 201);
    })));
    final s = await api.crearSolicitud(
        const NuevaSolicitud(equipoId: 1, equipoNombre: 'E', cantidad: 1, motivo: ''), 'abc-123-xyz');
    expect(clave, 'abc-123-xyz');
    expect(s.confirmadaPorServidor, isTrue);
  });
}
