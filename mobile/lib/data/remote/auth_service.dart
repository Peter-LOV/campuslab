import '../../core/config.dart';
import '../../core/log/app_log.dart';
import '../../core/session/session_store.dart';
import '../../domain/contracts.dart';
import '../../domain/models.dart';
import 'api_client.dart';

/// Autenticacion con el backend + politica de sesion offline (RF03, RF06, RF12).
class AuthService implements AuthGateway {
  final ApiClient _api;
  final SessionStore _store;
  final LocalDataCleaner _limpiador;
  final DateTime Function() _reloj;
  Sesion? _sesion;

  AuthService(this._api, this._store, this._limpiador, {DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now;

  @override
  Sesion? get sesionActual => _sesion;

  @override
  Future<String> servidorGuardado() => _store.servidorPreferido();

  static String normalizarServidor(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    final uri = Uri.tryParse(u);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      throw const RemoteFailure(TipoFallo.validacion, 'URL invalida. Ejemplo: http://192.168.1.10:8000');
    }
    return u;
  }

  @override
  Future<Sesion> iniciarSesion({required String servidor, required String usuario, required String clave}) async {
    final url = normalizarServidor(servidor);
    _store.servidorActual = url;
    final dynamic r;
    try {
      r = await _api.post('/auth/login', cuerpo: {'username': usuario.trim(), 'password': clave}, autenticado: false);
    } on RemoteFailure catch (f) {
      if (f.status == 401) {
        throw RemoteFailure(TipoFallo.noAutorizado, f.mensaje, status: 401, codigo: f.codigo);
      }
      rethrow;
    }
    final m = r as Map<String, dynamic>;
    final u = Usuario.fromJson(m['usuario'] as Map<String, dynamic>);

    // RF12: si los datos locales son de otro usuario, se eliminan antes de continuar.
    final propietario = await _store.propietarioDatos();
    if (propietario != null && propietario != u.username) {
      await _limpiador.borrarTodo();
      AppLog.auth('datos locales de otro usuario eliminados');
    }
    await _store.guardarSesion(
      access: m['access_token'] as String,
      refresh: m['refresh_token'] as String,
      usuario: u,
      servidor: url,
    );
    await _store.guardarPropietarioDatos(u.username);
    await _store.guardarServidorPreferido(url);
    AppLog.auth('login en linea OK usuario=${u.username}');
    return _sesion = Sesion(
      usuario: u,
      servidor: url,
      ultimaAutenticacionEnLinea: _reloj().toUtc(),
      restauradaSinRed: false,
    );
  }

  @override
  Future<Sesion?> restaurarSesionLocal() async {
    final d = await _store.leer();
    if (d == null || !d.tieneRefresh) {
      AppLog.auth('sin sesion local');
      return null;
    }
    final edad = _reloj().toUtc().difference(d.ultimaAuthEnLinea);
    if (edad > AppConfig.graciaOffline) {
      AppLog.auth('sesion local vencida (${edad.inHours} h sin autenticarse en linea)');
      return null;
    }
    _store.servidorActual = d.servidor;
    AppLog.auth('sesion restaurada localmente usuario=${d.usuario.username}');
    return _sesion = Sesion(
      usuario: d.usuario,
      servidor: d.servidor,
      ultimaAutenticacionEnLinea: d.ultimaAuthEnLinea,
      restauradaSinRed: true,
    );
  }

  @override
  Future<void> cerrarSesion() async {
    final refresh = await _store.refreshToken();
    if (refresh != null) {
      try {
        await _api.post('/auth/logout', cuerpo: {'refresh_token': refresh}, autenticado: false);
        AppLog.auth('refresh token revocado en el servidor');
      } on RemoteFailure catch (f) {
        // Sin servidor igual se cierra la sesion local; el refresh expira solo.
        AppLog.auth('no se pudo revocar en el servidor (${f.tipo.name}); se cierra localmente');
      }
    }
    await _store.borrar();
    await _limpiador.borrarTodo();
    await _store.guardarPropietarioDatos(null);
    _sesion = null;
    AppLog.auth('sesion cerrada y datos locales eliminados');
  }
}
