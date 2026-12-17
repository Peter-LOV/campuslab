import 'package:flutter/foundation.dart';

import '../core/log/app_log.dart';
import '../domain/contracts.dart';
import '../domain/models.dart';

enum FaseApp { iniciando, sinSesion, conSesion }

/// Logica de aplicacion: coordina sesion, conectividad y repositorios. La UI solo lee este estado.
class AppController extends ChangeNotifier {
  final AuthGateway auth;
  final ConnectivityStatus conexion;
  final EquiposRepository equiposRepo;
  final SolicitudesRepository solicitudesRepo;

  AppController({
    required this.auth,
    required this.conexion,
    required this.equiposRepo,
    required this.solicitudesRepo,
  });

  FaseApp fase = FaseApp.iniciando;
  Sesion? sesion;
  List<Equipo> equipos = const [];
  List<Solicitud> solicitudes = const [];
  DateTime? ultimaEquipos;
  DateTime? ultimaSolicitudes;
  int pendientes = 0;
  bool sincronizando = false;
  RemoteFailure? ultimoFallo;
  String? avisoLogin;
  EstadoConexion _estadoAnterior = EstadoConexion.verificando;

  bool get enLinea => conexion.estado.value == EstadoConexion.enLinea;

  /// Arranque 100% local: no espera a la red (RF06, P04).
  Future<void> arrancar() async {
    conexion.estado.addListener(_alCambiarConexion);
    final restaurada = await auth.restaurarSesionLocal();
    if (restaurada != null) {
      sesion = restaurada;
      fase = FaseApp.conSesion;
      await cargarLocal();
    } else {
      fase = FaseApp.sinSesion;
      notifyListeners();
    }
    conexion.iniciar(); // la sincronizacion se dispara cuando el monitor confirme "en linea"
  }

  void _alCambiarConexion() {
    final actual = conexion.estado.value;
    if (actual == EstadoConexion.enLinea && _estadoAnterior != EstadoConexion.enLinea) {
      AppLog.sync('conexion recuperada: sincronizando');
      sincronizar();
    }
    _estadoAnterior = actual;
    notifyListeners();
  }

  Future<void> cargarLocal() async {
    equipos = await equiposRepo.listarLocal();
    solicitudes = await solicitudesRepo.listarLocal();
    ultimaEquipos = await equiposRepo.ultimaActualizacion();
    ultimaSolicitudes = await solicitudesRepo.ultimaActualizacion();
    pendientes = await solicitudesRepo.pendientes();
    notifyListeners();
  }

  /// Envia la cola y refresca la cache. Devuelve null si todo salio bien o el error para mostrar.
  Future<RemoteFailure?> sincronizar({bool forzar = false}) async {
    if (fase != FaseApp.conSesion || sincronizando) return null;
    sincronizando = true;
    notifyListeners();
    try {
      final r = await solicitudesRepo.enviarPendientes();
      final huboCambios = r.enviadas > 0 || r.rechazadas > 0;
      await equiposRepo.refrescar(forzar: forzar || huboCambios);
      await solicitudesRepo.refrescar(forzar: forzar || huboCambios);
      ultimoFallo = null;
      AppLog.sync('sincronizacion OK (enviadas=${r.enviadas}, rechazadas=${r.rechazadas})');
    } on RemoteFailure catch (f) {
      ultimoFallo = f;
      AppLog.sync('sincronizacion fallida: ${f.tipo.name}');
      if (f.tipo == TipoFallo.sesionExpirada) {
        _sesionExpirada();
      } else {
        conexion.verificarAhora();
      }
    } finally {
      sincronizando = false;
      if (fase == FaseApp.conSesion) {
        await cargarLocal();
      } else {
        notifyListeners();
      }
    }
    return ultimoFallo;
  }

  Future<void> iniciarSesion(String servidor, String usuario, String clave) async {
    sesion = await auth.iniciarSesion(servidor: servidor, usuario: usuario, clave: clave);
    avisoLogin = null;
    fase = FaseApp.conSesion;
    await cargarLocal();
    await conexion.verificarAhora();
    await sincronizar(forzar: true);
  }

  Future<String> servidorGuardado() => auth.servidorGuardado();

  Future<ResultadoOperacion> crearSolicitud(NuevaSolicitud nueva) async {
    final r = await solicitudesRepo.crear(nueva);
    if (r.tipo == TipoResultado.confirmada) {
      try {
        await equiposRepo.refrescar(forzar: true); // stock actualizado desde el servidor
      } on RemoteFailure catch (f) {
        AppLog.sync('no se pudo refrescar stock: ${f.tipo.name}');
      }
    }
    await cargarLocal();
    return r;
  }

  /// Requiere confirmacion del servidor: sin conexion NO se hace nada local (RF11).
  Future<Solicitud> cancelar(Solicitud s) async {
    if (!enLinea) {
      AppLog.ui('cancelacion bloqueada: sin servidor');
      throw RemoteFailure(
        conexion.estado.value == EstadoConexion.sinRed ? TipoFallo.sinRed : TipoFallo.servidorNoDisponible,
        'Cancelar requiere conexion con el servidor. No se realizo ningun cambio.',
      );
    }
    try {
      final c = await solicitudesRepo.cancelar(s.id!);
      try {
        await equiposRepo.refrescar(forzar: true);
      } on RemoteFailure catch (_) {
        // el stock se actualizara en la proxima sincronizacion
      }
      return c;
    } on RemoteFailure catch (f) {
      if (f.tipo == TipoFallo.sesionExpirada) _sesionExpirada();
      if (f.esDeComunicacion) conexion.verificarAhora();
      rethrow;
    } finally {
      if (fase == FaseApp.conSesion) await cargarLocal();
    }
  }

  Future<void> descartar(Solicitud s) async {
    await solicitudesRepo.descartar(s.clave);
    await cargarLocal();
  }

  Future<void> cerrarSesion() async {
    await auth.cerrarSesion();
    sesion = null;
    equipos = const [];
    solicitudes = const [];
    ultimaEquipos = null;
    ultimaSolicitudes = null;
    pendientes = 0;
    ultimoFallo = null;
    fase = FaseApp.sinSesion;
    notifyListeners();
  }

  void _sesionExpirada() {
    // Los datos locales se conservan: si vuelve a entrar el MISMO usuario siguen disponibles;
    // si entra otro, AuthService los elimina (RF12).
    avisoLogin = 'La sesion expiro en el servidor. Inicie sesion nuevamente.';
    sesion = null;
    fase = FaseApp.sinSesion;
    AppLog.auth('sesion expirada: se solicita login');
  }

  void alPasarASegundoPlano() => conexion.detener();

  void alVolverAPrimerPlano() {
    conexion.iniciar();
  }

  @override
  void dispose() {
    conexion.estado.removeListener(_alCambiarConexion);
    conexion.detener();
    super.dispose();
  }
}
