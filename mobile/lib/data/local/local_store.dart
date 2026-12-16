import '../../domain/contracts.dart';
import '../../domain/models.dart';

/// Operacion pendiente de enviar al servidor (Nivel 3: escritura offline).
class OperacionPendiente {
  final String clave; // Idempotency-Key
  final String tipo; // por ahora solo 'crear_solicitud'
  final NuevaSolicitud datos;
  final String estado; // EN_COLA | RECHAZADA
  final int intentos;
  final String? ultimoError;
  final DateTime creadoEn;

  const OperacionPendiente({
    required this.clave,
    required this.tipo,
    required this.datos,
    required this.estado,
    required this.intentos,
    required this.ultimoError,
    required this.creadoEn,
  });

  /// Vista de la operacion como solicitud NO confirmada (RNF08).
  Solicitud comoSolicitud() => Solicitud(
        id: null,
        clave: clave,
        equipoId: datos.equipoId,
        equipoNombre: datos.equipoNombre,
        cantidad: datos.cantidad,
        motivo: datos.motivo,
        estado: estado,
        creadoEn: creadoEn,
        actualizadoEn: creadoEn,
        confirmadaPorServidor: false,
        detalleError: ultimoError,
      );
}

/// Abstraccion del almacenamiento local: la implementa SQLite y, en los tests, un fake en memoria.
abstract class LocalStore implements LocalDataCleaner {
  Future<List<Equipo>> equipos();
  Future<Equipo?> equipo(int id);

  /// Reemplaza el catalogo completo en UNA transaccion (si falla, queda el anterior).
  Future<void> reemplazarEquipos(List<Equipo> equipos, DateTime cuando);

  Future<List<Solicitud>> solicitudes();
  Future<void> reemplazarSolicitudes(List<Solicitud> solicitudes, DateTime cuando);
  Future<void> guardarSolicitud(Solicitud solicitud);

  Future<List<OperacionPendiente>> pendientes();
  Future<void> encolar(OperacionPendiente op);
  Future<void> quitarPendiente(String clave);
  Future<void> marcarPendiente(String clave, {required String estado, required int intentos, String? error});

  Future<DateTime?> ultimaSincronizacion(String recurso);
}
