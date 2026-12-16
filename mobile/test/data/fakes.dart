import 'package:campuslab/data/local/local_store.dart';
import 'package:campuslab/domain/contracts.dart';
import 'package:campuslab/domain/models.dart';

/// LocalStore en memoria para probar la logica de los repositorios sin SQLite.
class FakeLocalStore implements LocalStore {
  final List<Equipo> _equipos = [];
  final Map<int, Solicitud> _solicitudes = {};
  final Map<String, OperacionPendiente> _outbox = {};
  final Map<String, DateTime> _meta = {};

  @override
  Future<List<Equipo>> equipos() async => List.of(_equipos);

  @override
  Future<Equipo?> equipo(int id) async {
    for (final e in _equipos) {
      if (e.id == id) return e;
    }
    return null;
  }

  @override
  Future<void> reemplazarEquipos(List<Equipo> equipos, DateTime cuando) async {
    _equipos
      ..clear()
      ..addAll(equipos);
    _meta['equipos'] = cuando;
  }

  @override
  Future<List<Solicitud>> solicitudes() async => _solicitudes.values.toList();

  @override
  Future<void> reemplazarSolicitudes(List<Solicitud> solicitudes, DateTime cuando) async {
    _solicitudes
      ..clear()
      ..addEntries(solicitudes.map((s) => MapEntry(s.id!, s)));
    _meta['solicitudes'] = cuando;
  }

  @override
  Future<void> guardarSolicitud(Solicitud solicitud) async {
    _solicitudes[solicitud.id!] = solicitud;
  }

  @override
  Future<List<OperacionPendiente>> pendientes() async => _outbox.values.toList();

  @override
  Future<void> encolar(OperacionPendiente op) async {
    _outbox[op.clave] = op;
  }

  @override
  Future<void> quitarPendiente(String clave) async {
    _outbox.remove(clave);
  }

  @override
  Future<void> marcarPendiente(String clave, {required String estado, required int intentos, String? error}) async {
    final o = _outbox[clave]!;
    _outbox[clave] = OperacionPendiente(
      clave: o.clave,
      tipo: o.tipo,
      datos: o.datos,
      estado: estado,
      intentos: intentos,
      ultimoError: error,
      creadoEn: o.creadoEn,
    );
  }

  @override
  Future<DateTime?> ultimaSincronizacion(String recurso) async => _meta[recurso];

  @override
  Future<void> borrarTodo() async {
    _equipos.clear();
    _solicitudes.clear();
    _outbox.clear();
    _meta.clear();
  }
}

/// API simulada SOLO para pruebas unitarias (la app real usa el backend).
class FakeCampusApi implements CampusApi {
  RemoteFailure? fallo;
  final List<Equipo> equiposServidor = [];
  final Map<String, Solicitud> creadasPorClave = {};
  int llamadasListar = 0;
  int llamadasCrear = 0;

  @override
  Future<List<Equipo>> listarEquipos() async {
    llamadasListar++;
    if (fallo != null) throw fallo!;
    return List.of(equiposServidor);
  }

  @override
  Future<Equipo> obtenerEquipo(int id) async {
    if (fallo != null) throw fallo!;
    return equiposServidor.firstWhere((e) => e.id == id);
  }

  @override
  Future<List<Solicitud>> listarSolicitudes() async {
    if (fallo != null) throw fallo!;
    return creadasPorClave.values.toList();
  }

  @override
  Future<Solicitud> crearSolicitud(NuevaSolicitud nueva, String idempotencyKey) async {
    llamadasCrear++;
    if (fallo != null) throw fallo!;
    return creadasPorClave.putIfAbsent(
      idempotencyKey,
      () => Solicitud(
        id: creadasPorClave.length + 1,
        clave: idempotencyKey,
        equipoId: nueva.equipoId,
        equipoNombre: nueva.equipoNombre,
        cantidad: nueva.cantidad,
        motivo: nueva.motivo,
        estado: EstadoSolicitud.registrada,
        creadoEn: DateTime.utc(2026, 1, 1),
        actualizadoEn: DateTime.utc(2026, 1, 1),
        confirmadaPorServidor: true,
      ),
    );
  }

  @override
  Future<Solicitud> cancelarSolicitud(int id) async {
    if (fallo != null) throw fallo!;
    final s = creadasPorClave.values.firstWhere((x) => x.id == id);
    return Solicitud(
      id: s.id,
      clave: s.clave,
      equipoId: s.equipoId,
      equipoNombre: s.equipoNombre,
      cantidad: s.cantidad,
      motivo: s.motivo,
      estado: EstadoSolicitud.cancelada,
      creadoEn: s.creadoEn,
      actualizadoEn: s.actualizadoEn,
      confirmadaPorServidor: true,
    );
  }
}

Equipo equipoDePrueba(int id, {int stock = 3}) => Equipo(
      id: id,
      codigo: 'LAB-00$id',
      nombre: 'Equipo $id',
      categoria: 'Prueba',
      descripcion: 'Descripcion',
      laboratorio: 'Lab',
      stockTotal: stock,
      stockDisponible: stock,
      actualizadoEn: DateTime.utc(2026, 1, 1),
    );
