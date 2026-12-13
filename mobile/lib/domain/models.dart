// Modelos de dominio compartidos por todas las capas (contrato base).
// JSON del servidor y columnas SQLite usan los mismos nombres snake_case.

DateTime _fecha(Object? v) {
  if (v is String && v.isNotEmpty) {
    return DateTime.parse(v).toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

int _entero(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.parse(v);
  throw const FormatException('Se esperaba un entero');
}

String _texto(Object? v) => v == null ? '' : v.toString();

class Usuario {
  final int id;
  final String username;
  final String nombre;

  const Usuario({required this.id, required this.username, required this.nombre});

  factory Usuario.fromJson(Map<String, dynamic> j) => Usuario(
        id: _entero(j['id']),
        username: _texto(j['username']),
        nombre: _texto(j['nombre']),
      );

  Map<String, dynamic> toJson() => {'id': id, 'username': username, 'nombre': nombre};
}

class Sesion {
  final Usuario usuario;
  final String servidor;
  final DateTime ultimaAutenticacionEnLinea;

  /// true si se restauro sin red (solo lectura de datos locales + cola).
  final bool restauradaSinRed;

  const Sesion({
    required this.usuario,
    required this.servidor,
    required this.ultimaAutenticacionEnLinea,
    required this.restauradaSinRed,
  });
}

class Equipo {
  final int id;
  final String codigo;
  final String nombre;
  final String categoria;
  final String descripcion;
  final String laboratorio;
  final int stockTotal;
  final int stockDisponible;
  final DateTime actualizadoEn;

  const Equipo({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.categoria,
    required this.descripcion,
    required this.laboratorio,
    required this.stockTotal,
    required this.stockDisponible,
    required this.actualizadoEn,
  });

  factory Equipo.fromJson(Map<String, dynamic> j) => Equipo(
        id: _entero(j['id']),
        codigo: _texto(j['codigo']),
        nombre: _texto(j['nombre']),
        categoria: _texto(j['categoria']),
        descripcion: _texto(j['descripcion']),
        laboratorio: _texto(j['laboratorio']),
        stockTotal: _entero(j['stock_total']),
        stockDisponible: _entero(j['stock_disponible']),
        actualizadoEn: _fecha(j['actualizado_en']),
      );

  /// Misma forma para JSON y para la fila SQLite.
  Map<String, Object?> toMap() => {
        'id': id,
        'codigo': codigo,
        'nombre': nombre,
        'categoria': categoria,
        'descripcion': descripcion,
        'laboratorio': laboratorio,
        'stock_total': stockTotal,
        'stock_disponible': stockDisponible,
        'actualizado_en': actualizadoEn.toUtc().toIso8601String(),
      };

  factory Equipo.fromMap(Map<String, Object?> m) => Equipo.fromJson(Map<String, dynamic>.from(m));
}

class EstadoSolicitud {
  EstadoSolicitud._();
  static const registrada = 'REGISTRADA';
  static const cancelada = 'CANCELADA';
  static const enCola = 'EN_COLA';
  static const rechazada = 'RECHAZADA';
}

class Solicitud {
  /// Id del servidor; null mientras esta en la cola local.
  final int? id;

  /// Idempotency-Key con la que se creo (identifica tambien a las pendientes).
  final String clave;
  final int equipoId;
  final String equipoNombre;
  final int cantidad;
  final String motivo;
  final String estado;
  final DateTime creadoEn;
  final DateTime actualizadoEn;

  /// true si los datos vienen confirmados por el servidor (RNF08).
  final bool confirmadaPorServidor;

  /// Motivo de rechazo o ultimo error al sincronizar (solo para EN_COLA/RECHAZADA).
  final String? detalleError;

  const Solicitud({
    required this.id,
    required this.clave,
    required this.equipoId,
    required this.equipoNombre,
    required this.cantidad,
    required this.motivo,
    required this.estado,
    required this.creadoEn,
    required this.actualizadoEn,
    required this.confirmadaPorServidor,
    this.detalleError,
  });

  factory Solicitud.fromJson(Map<String, dynamic> j) => Solicitud(
        id: _entero(j['id']),
        clave: _texto(j['idempotency_key']),
        equipoId: _entero(j['equipo_id']),
        equipoNombre: _texto(j['equipo_nombre']),
        cantidad: _entero(j['cantidad']),
        motivo: _texto(j['motivo']),
        estado: _texto(j['estado']),
        creadoEn: _fecha(j['creado_en']),
        actualizadoEn: _fecha(j['actualizado_en']),
        confirmadaPorServidor: true,
      );

  /// Fila de la tabla `solicitudes` (solo confirmadas por el servidor).
  Map<String, Object?> toMap() => {
        'id': id,
        'idempotency_key': clave,
        'equipo_id': equipoId,
        'equipo_nombre': equipoNombre,
        'cantidad': cantidad,
        'motivo': motivo,
        'estado': estado,
        'creado_en': creadoEn.toUtc().toIso8601String(),
        'actualizado_en': actualizadoEn.toUtc().toIso8601String(),
      };

  factory Solicitud.fromMap(Map<String, Object?> m) => Solicitud.fromJson(Map<String, dynamic>.from(m));

  bool get esPendienteLocal => estado == EstadoSolicitud.enCola;
  bool get esCancelable => confirmadaPorServidor && estado == EstadoSolicitud.registrada;
}

class NuevaSolicitud {
  final int equipoId;
  final String equipoNombre;
  final int cantidad;
  final String motivo;

  const NuevaSolicitud({
    required this.equipoId,
    required this.equipoNombre,
    required this.cantidad,
    required this.motivo,
  });

  Map<String, dynamic> toJson() => {'equipo_id': equipoId, 'cantidad': cantidad, 'motivo': motivo};
}

/// Estado de comunicacion que ve el usuario (RF08).
enum EstadoConexion { verificando, enLinea, sinRed, servidorNoDisponible }

enum TipoFallo {
  sinRed,
  servidorNoDisponible,
  tiempoAgotado,
  noAutorizado,
  sesionExpirada,
  conflicto,
  validacion,
  noEncontrado,
  servidor,
  respuestaInvalida,
  desconocido,
}

/// Unico tipo de error que sale de la capa remota.
class RemoteFailure implements Exception {
  final TipoFallo tipo;
  final String mensaje;
  final int? status;
  final String? codigo;

  const RemoteFailure(this.tipo, this.mensaje, {this.status, this.codigo});

  /// Fallos en los que la operacion puede reintentarse mas tarde (outbox).
  bool get esDeComunicacion =>
      tipo == TipoFallo.sinRed ||
      tipo == TipoFallo.servidorNoDisponible ||
      tipo == TipoFallo.tiempoAgotado ||
      tipo == TipoFallo.servidor;

  @override
  String toString() => 'RemoteFailure($tipo, $status, $codigo): $mensaje';
}

enum TipoResultado { confirmada, encolada, rechazada }

class ResultadoOperacion {
  final TipoResultado tipo;
  final Solicitud? solicitud;
  final String mensaje;

  const ResultadoOperacion(this.tipo, this.mensaje, {this.solicitud});
}

class ResultadoSincronizacion {
  final int enviadas;
  final int rechazadas;
  final int restantes;

  const ResultadoSincronizacion({required this.enviadas, required this.rechazadas, required this.restantes});
}
