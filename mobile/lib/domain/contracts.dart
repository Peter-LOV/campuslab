// Interfaces que separan las 4 partes del equipo. Ver docs/contratos.md.
import 'package:flutter/foundation.dart';

import 'models.dart';

/// Cliente tipado de la API REST. Implementa: Parte C. Usa: Parte B.
/// Todos los metodos lanzan [RemoteFailure] ante cualquier error.
abstract class CampusApi {
  Future<List<Equipo>> listarEquipos();
  Future<Equipo> obtenerEquipo(int id);
  Future<List<Solicitud>> listarSolicitudes();
  Future<Solicitud> crearSolicitud(NuevaSolicitud nueva, String idempotencyKey);
  Future<Solicitud> cancelarSolicitud(int id);
}

/// Autenticacion y sesion. Implementa: Parte C. Usa: Parte D.
abstract class AuthGateway {
  Sesion? get sesionActual;

  /// Requiere servidor. Lanza [RemoteFailure].
  Future<Sesion> iniciarSesion({required String servidor, required String usuario, required String clave});

  /// Solo lee el almacenamiento seguro: NUNCA usa la red (RF06).
  /// Devuelve null si no hay sesion o si vencio la gracia offline.
  Future<Sesion?> restaurarSesionLocal();

  /// Borra credenciales locales e intenta revocar en el servidor (mejor esfuerzo).
  Future<void> cerrarSesion();

  /// Ultimo servidor usado (para precargar la pantalla de login).
  Future<String> servidorGuardado();
}

/// Estado de conectividad (red del dispositivo + salud del backend). Implementa: Parte C.
abstract class ConnectivityStatus {
  ValueListenable<EstadoConexion> get estado;
  Future<EstadoConexion> verificarAhora();
  void iniciar();
  void detener();
}

/// Catalogo de equipos con cache local. Implementa: Parte B.
abstract class EquiposRepository {
  Future<List<Equipo>> listarLocal();
  Future<Equipo?> obtenerLocal(int id);
  Future<DateTime?> ultimaActualizacion();

  /// Pide al servidor y reemplaza la cache en una transaccion.
  /// Devuelve la cantidad de registros, o -1 si no se pidio por el TTL.
  /// Lanza [RemoteFailure] sin tocar los datos locales.
  Future<int> refrescar({bool forzar = false});
}

/// Solicitudes de prestamo con cola de operaciones pendientes. Implementa: Parte B.
abstract class SolicitudesRepository {
  /// Confirmadas por el servidor + pendientes/rechazadas de la cola local.
  Future<List<Solicitud>> listarLocal();
  Future<DateTime?> ultimaActualizacion();
  Future<int> refrescar({bool forzar = false});

  /// Intenta en linea; si el problema es de comunicacion la deja EN_COLA (nunca la da por confirmada).
  Future<ResultadoOperacion> crear(NuevaSolicitud nueva);

  /// Solo en linea. Lanza [RemoteFailure] y no cambia nada local si falla.
  Future<Solicitud> cancelar(int id);

  Future<int> pendientes();
  Future<ResultadoSincronizacion> enviarPendientes();
  Future<void> descartar(String clave);
}

/// Borrado total de datos locales al cerrar sesion (RF12). Implementa: Parte B.
abstract class LocalDataCleaner {
  Future<void> borrarTodo();
}
