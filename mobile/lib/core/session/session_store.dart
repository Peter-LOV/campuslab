import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models.dart';
import '../config.dart';
import '../log/app_log.dart';

/// Acceso a tokens para el ApiClient (permite probarlo sin almacenamiento real).
abstract class TokenStore {
  Future<String?> accessToken();
  Future<String?> refreshToken();
  Future<void> guardarTokens(String access, String refresh);

  /// El servidor rechazo el refresh token: se borran tokens (no los datos locales).
  Future<void> alExpirarSesion();
}

/// Datos de sesion guardados en el dispositivo.
class DatosSesion {
  final Usuario usuario;
  final String servidor;
  final DateTime ultimaAuthEnLinea;
  final bool tieneRefresh;

  const DatosSesion(this.usuario, this.servidor, this.ultimaAuthEnLinea, this.tieneRefresh);
}

/// Credenciales en almacenamiento seguro (Android Keystore) - RNF07.
/// El servidor (no secreto) y el propietario de los datos locales van en SharedPreferences.
class SessionStore implements TokenStore {
  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kUsuario = 'usuario_json';
  static const _kUltimaAuth = 'ultima_auth_en_linea';
  static const _kServidorSesion = 'servidor_sesion';
  static const _kServidorPref = 'servidor_url';
  static const _kPropietario = 'propietario_datos';

  final FlutterSecureStorage _seguro;
  String _servidorActual = AppConfig.apiBaseUrlPorDefecto;

  SessionStore({FlutterSecureStorage? seguro}) : _seguro = seguro ?? FlutterSecureStorage();

  /// URL base que usan ApiClient y ConnectivityMonitor.
  String get servidorActual => _servidorActual;
  set servidorActual(String valor) => _servidorActual = valor;

  Future<String> servidorPreferido() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kServidorPref) ?? AppConfig.apiBaseUrlPorDefecto;
  }

  Future<void> guardarServidorPreferido(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kServidorPref, url);
  }

  Future<String?> propietarioDatos() async => (await SharedPreferences.getInstance()).getString(_kPropietario);

  Future<void> guardarPropietarioDatos(String? username) async {
    final prefs = await SharedPreferences.getInstance();
    if (username == null) {
      await prefs.remove(_kPropietario);
    } else {
      await prefs.setString(_kPropietario, username);
    }
  }

  Future<void> guardarSesion({
    required String access,
    required String refresh,
    required Usuario usuario,
    required String servidor,
  }) async {
    await _seguro.write(key: _kAccess, value: access);
    await _seguro.write(key: _kRefresh, value: refresh);
    await _seguro.write(key: _kUsuario, value: jsonEncode(usuario.toJson()));
    await _seguro.write(key: _kServidorSesion, value: servidor);
    await _seguro.write(key: _kUltimaAuth, value: DateTime.now().toUtc().toIso8601String());
    _servidorActual = servidor;
  }

  Future<DatosSesion?> leer() async {
    try {
      final usuarioJson = await _seguro.read(key: _kUsuario);
      final servidor = await _seguro.read(key: _kServidorSesion);
      final ultima = await _seguro.read(key: _kUltimaAuth);
      final refresh = await _seguro.read(key: _kRefresh);
      if (usuarioJson == null || servidor == null || ultima == null) return null;
      final usuario = Usuario.fromJson(jsonDecode(usuarioJson) as Map<String, dynamic>);
      return DatosSesion(usuario, servidor, DateTime.parse(ultima), refresh != null);
    } catch (e) {
      // Almacenamiento danado o ilegible: se trata como "sin sesion" (no se cierra la app).
      AppLog.auth('no se pudo leer la sesion local: ${e.runtimeType}');
      return null;
    }
  }

  Future<void> borrar() async {
    for (final k in [_kAccess, _kRefresh, _kUsuario, _kUltimaAuth, _kServidorSesion]) {
      await _seguro.delete(key: k);
    }
  }

  @override
  Future<String?> accessToken() => _seguro.read(key: _kAccess);

  @override
  Future<String?> refreshToken() => _seguro.read(key: _kRefresh);

  @override
  Future<void> guardarTokens(String access, String refresh) async {
    await _seguro.write(key: _kAccess, value: access);
    await _seguro.write(key: _kRefresh, value: refresh);
    await _seguro.write(key: _kUltimaAuth, value: DateTime.now().toUtc().toIso8601String());
  }

  @override
  Future<void> alExpirarSesion() async {
    await _seguro.delete(key: _kAccess);
    await _seguro.delete(key: _kRefresh);
    AppLog.auth('sesion expirada en el servidor: tokens eliminados');
  }
}
