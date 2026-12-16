import 'package:campuslab/core/ids.dart';
import 'package:campuslab/data/repositories/equipos_repository_impl.dart';
import 'package:campuslab/data/repositories/solicitudes_repository_impl.dart';
import 'package:campuslab/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakeLocalStore local;
  late FakeCampusApi api;
  var ahora = DateTime.utc(2026, 12, 1, 10);

  setUp(() {
    local = FakeLocalStore();
    api = FakeCampusApi()..equiposServidor.addAll([equipoDePrueba(1), equipoDePrueba(2)]);
    ahora = DateTime.utc(2026, 12, 1, 10);
  });

  group('EquiposRepository', () {
    test('refresca y guarda fecha de ultima actualizacion', () async {
      final repo = EquiposRepositoryImpl(local, api, reloj: () => ahora);
      expect(await repo.refrescar(), 2);
      expect((await repo.listarLocal()).length, 2);
      expect(await repo.ultimaActualizacion(), ahora);
    });

    test('respeta el TTL y no pide al servidor de nuevo', () async {
      final repo = EquiposRepositoryImpl(local, api, reloj: () => ahora);
      await repo.refrescar();
      ahora = ahora.add(const Duration(seconds: 10));
      expect(await repo.refrescar(), -1);
      expect(api.llamadasListar, 1);
      expect(await repo.refrescar(forzar: true), 2);
      expect(api.llamadasListar, 2);
    });

    test('si el servidor falla la cache local queda intacta (RNF08)', () async {
      final repo = EquiposRepositoryImpl(local, api, reloj: () => ahora);
      await repo.refrescar();
      api.fallo = const RemoteFailure(TipoFallo.servidorNoDisponible, 'caido');
      await expectLater(repo.refrescar(forzar: true), throwsA(isA<RemoteFailure>()));
      expect((await repo.listarLocal()).length, 2);
      expect(await repo.ultimaActualizacion(), ahora);
    });
  });

  group('SolicitudesRepository', () {
    const nueva = NuevaSolicitud(equipoId: 1, equipoNombre: 'Equipo 1', cantidad: 1, motivo: 'p');

    test('en linea queda confirmada', () async {
      final repo = SolicitudesRepositoryImpl(local, api, reloj: () => ahora);
      final r = await repo.crear(nueva);
      expect(r.tipo, TipoResultado.confirmada);
      expect((await repo.listarLocal()).single.confirmadaPorServidor, isTrue);
    });

    test('sin servidor queda EN_COLA, nunca confirmada (RF11)', () async {
      final repo = SolicitudesRepositoryImpl(local, api, reloj: () => ahora);
      api.fallo = const RemoteFailure(TipoFallo.sinRed, 'sin red');
      final r = await repo.crear(nueva);
      expect(r.tipo, TipoResultado.encolada);
      final lista = await repo.listarLocal();
      expect(lista.single.estado, EstadoSolicitud.enCola);
      expect(lista.single.confirmadaPorServidor, isFalse);
      expect(await repo.pendientes(), 1);
    });

    test('al reconectar envia la cola con la misma Idempotency-Key', () async {
      var n = 0;
      final repo = SolicitudesRepositoryImpl(local, api, reloj: () => ahora, generarClave: () => 'clave-${++n}');
      api.fallo = const RemoteFailure(TipoFallo.tiempoAgotado, 'timeout');
      await repo.crear(nueva);
      api.fallo = null;
      final r = await repo.enviarPendientes();
      expect(r.enviadas, 1);
      expect(r.restantes, 0);
      expect(api.creadasPorClave.keys, ['clave-1']);
      expect((await repo.listarLocal()).single.estado, EstadoSolicitud.registrada);
    });

    test('rechazo del servidor marca RECHAZADA y no reintenta', () async {
      final repo = SolicitudesRepositoryImpl(local, api, reloj: () => ahora);
      api.fallo = const RemoteFailure(TipoFallo.sinRed, 'sin red');
      await repo.crear(nueva);
      api.fallo = const RemoteFailure(TipoFallo.conflicto, 'sin stock', status: 409, codigo: 'STOCK_INSUFICIENTE');
      final r = await repo.enviarPendientes();
      expect(r.rechazadas, 1);
      expect((await repo.listarLocal()).single.estado, EstadoSolicitud.rechazada);
      expect(await repo.pendientes(), 0);
    });

    test('cancelar sin servidor lanza error y no cambia nada local', () async {
      final repo = SolicitudesRepositoryImpl(local, api, reloj: () => ahora);
      final r = await repo.crear(nueva);
      api.fallo = const RemoteFailure(TipoFallo.servidorNoDisponible, 'caido');
      await expectLater(repo.cancelar(r.solicitud!.id!), throwsA(isA<RemoteFailure>()));
      expect((await repo.listarLocal()).single.estado, EstadoSolicitud.registrada);
    });
  });

  test('uuid v4 con formato valido', () {
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(nuevoUuidV4()), isTrue);
  });
}
