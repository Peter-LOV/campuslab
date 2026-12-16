import '../../core/config.dart';
import '../../core/ids.dart';
import '../../core/log/app_log.dart';
import '../../domain/contracts.dart';
import '../../domain/models.dart';
import '../local/local_store.dart';

/// Solicitudes con cola persistente de operaciones (outbox) e idempotencia.
class SolicitudesRepositoryImpl implements SolicitudesRepository {
  final LocalStore _local;
  final CampusApi _api;
  final DateTime Function() _reloj;
  final String Function() _generarClave;
  bool _enviando = false;

  SolicitudesRepositoryImpl(
    this._local,
    this._api, {
    DateTime Function()? reloj,
    String Function()? generarClave,
  })  : _reloj = reloj ?? DateTime.now,
        _generarClave = generarClave ?? nuevoUuidV4;

  @override
  Future<List<Solicitud>> listarLocal() async {
    final pendientes = (await _local.pendientes()).map((o) => o.comoSolicitud()).toList();
    final confirmadas = await _local.solicitudes();
    // Las pendientes primero: el usuario debe ver claramente lo que NO esta confirmado.
    return [...pendientes.reversed, ...confirmadas];
  }

  @override
  Future<DateTime?> ultimaActualizacion() => _local.ultimaSincronizacion('solicitudes');

  @override
  Future<int> refrescar({bool forzar = false}) async {
    final ultima = await ultimaActualizacion();
    if (!forzar && ultima != null && _reloj().difference(ultima) < AppConfig.ttlRefresco) {
      AppLog.sync('solicitudes: cache reciente, no se pide al servidor');
      return -1;
    }
    final remotas = await _api.listarSolicitudes();
    await _local.reemplazarSolicitudes(remotas, _reloj().toUtc());
    AppLog.sync('solicitudes: ${remotas.length} actualizadas');
    return remotas.length;
  }

  @override
  Future<ResultadoOperacion> crear(NuevaSolicitud nueva) async {
    final clave = _generarClave();
    try {
      final creada = await _api.crearSolicitud(nueva, clave);
      await _local.guardarSolicitud(creada);
      AppLog.sync('solicitud confirmada por el servidor id=${creada.id}');
      return ResultadoOperacion(TipoResultado.confirmada, 'Solicitud registrada en el servidor', solicitud: creada);
    } on RemoteFailure catch (f) {
      if (f.esDeComunicacion) {
        // Timeout incluido: aunque el servidor la hubiera recibido, reenviar con la misma clave no duplica.
        final op = OperacionPendiente(
          clave: clave,
          tipo: 'crear_solicitud',
          datos: nueva,
          estado: EstadoSolicitud.enCola,
          intentos: 1,
          ultimoError: f.mensaje,
          creadoEn: _reloj().toUtc(),
        );
        await _local.encolar(op);
        AppLog.sync('solicitud EN COLA (${f.tipo.name}); se enviara al reconectar');
        return ResultadoOperacion(
          TipoResultado.encolada,
          'Sin conexion con el servidor: la solicitud quedo EN COLA y NO esta confirmada. Se enviara automaticamente.',
          solicitud: op.comoSolicitud(),
        );
      }
      AppLog.sync('solicitud rechazada por el servidor: ${f.codigo ?? f.tipo.name}');
      return ResultadoOperacion(TipoResultado.rechazada, f.mensaje);
    }
  }

  @override
  Future<Solicitud> cancelar(int id) async {
    // Sin cola: liberar stock requiere confirmacion del servidor (RF11).
    final cancelada = await _api.cancelarSolicitud(id);
    await _local.guardarSolicitud(cancelada);
    AppLog.sync('solicitud cancelada id=$id');
    return cancelada;
  }

  @override
  Future<int> pendientes() async =>
      (await _local.pendientes()).where((o) => o.estado == EstadoSolicitud.enCola).length;

  @override
  Future<ResultadoSincronizacion> enviarPendientes() async {
    if (_enviando) {
      return ResultadoSincronizacion(enviadas: 0, rechazadas: 0, restantes: await pendientes());
    }
    _enviando = true;
    var enviadas = 0;
    var rechazadas = 0;
    try {
      final cola = (await _local.pendientes()).where((o) => o.estado == EstadoSolicitud.enCola);
      for (final op in cola) {
        try {
          final creada = await _api.crearSolicitud(op.datos, op.clave);
          await _local.guardarSolicitud(creada);
          await _local.quitarPendiente(op.clave);
          enviadas++;
          AppLog.sync('pendiente enviada id=${creada.id} intentos=${op.intentos + 1}');
        } on RemoteFailure catch (f) {
          if (f.esDeComunicacion || f.tipo == TipoFallo.sesionExpirada || f.tipo == TipoFallo.noAutorizado) {
            await _local.marcarPendiente(op.clave,
                estado: EstadoSolicitud.enCola, intentos: op.intentos + 1, error: f.mensaje);
            AppLog.sync('envio detenido (${f.tipo.name}); se reintentara');
            break; // sin servidor no tiene sentido seguir con las demas
          }
          await _local.marcarPendiente(op.clave,
              estado: EstadoSolicitud.rechazada, intentos: op.intentos + 1, error: f.mensaje);
          rechazadas++;
          AppLog.sync('pendiente RECHAZADA: ${f.codigo ?? f.tipo.name}');
        }
      }
    } finally {
      _enviando = false;
    }
    return ResultadoSincronizacion(enviadas: enviadas, rechazadas: rechazadas, restantes: await pendientes());
  }

  @override
  Future<void> descartar(String clave) async {
    await _local.quitarPendiente(clave);
    AppLog.sync('operacion local descartada');
  }
}
