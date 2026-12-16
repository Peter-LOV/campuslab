import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config.dart';
import '../../core/log/app_log.dart';
import '../../core/session/session_store.dart';
import '../../domain/models.dart';

/// Comprueba si hay Internet resolviendo un dominio publico (no usa nuestro servidor).
Future<bool> hayInternetPorDns() async {
  try {
    final r = await InternetAddress.lookup(AppConfig.hostVerificacionInternet).timeout(const Duration(seconds: 3));
    return r.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Cliente HTTP con tiempos finitos, renovacion de token y errores tipados (RNF02, RNF06).
class ApiClient {
  final http.Client _http;
  final TokenStore _tokens;
  final String Function() _base;
  final Future<bool> Function() _hayInternet;
  final Duration _timeout;
  Future<bool>? _refrescoEnCurso;

  ApiClient(
    this._http,
    this._tokens,
    this._base, {
    Future<bool> Function()? hayInternet,
    Duration? timeout,
  })  : _hayInternet = hayInternet ?? hayInternetPorDns,
        _timeout = timeout ?? AppConfig.timeoutPeticion;

  Future<dynamic> get(String ruta) => _enviar('GET', ruta);

  Future<dynamic> post(String ruta, {Object? cuerpo, Map<String, String>? cabeceras, bool autenticado = true}) =>
      _enviar('POST', ruta, cuerpo: cuerpo, cabeceras: cabeceras, autenticado: autenticado);

  Future<dynamic> patch(String ruta, {Object? cuerpo}) => _enviar('PATCH', ruta, cuerpo: cuerpo);

  Future<dynamic> _enviar(
    String metodo,
    String ruta, {
    Object? cuerpo,
    Map<String, String>? cabeceras,
    bool autenticado = true,
    bool esReintento = false,
  }) async {
    final Uri uri;
    try {
      uri = Uri.parse('${_base()}$ruta');
    } on FormatException {
      throw const RemoteFailure(TipoFallo.validacion, 'La URL del servidor no es valida');
    }
    final req = http.Request(metodo, uri)..headers['Accept'] = 'application/json';
    if (cuerpo != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(cuerpo);
    }
    if (cabeceras != null) req.headers.addAll(cabeceras);
    if (autenticado) {
      final token = await _tokens.accessToken();
      if (token == null) throw const RemoteFailure(TipoFallo.sesionExpirada, 'Inicie sesion nuevamente');
      req.headers['Authorization'] = 'Bearer $token';
    }

    final reloj = Stopwatch()..start();
    final http.Response resp;
    try {
      final enviado = await _http.send(req).timeout(_timeout);
      resp = await http.Response.fromStream(enviado).timeout(_timeout);
    } on TimeoutException {
      AppLog.net('$metodo $ruta -> TIMEOUT (${_timeout.inSeconds}s)');
      throw const RemoteFailure(TipoFallo.tiempoAgotado, 'El servidor no respondio a tiempo');
    } on HandshakeException {
      AppLog.net('$metodo $ruta -> error TLS');
      throw const RemoteFailure(TipoFallo.servidorNoDisponible, 'No se pudo establecer una conexion segura');
    } on SocketException catch (e) {
      throw await _sinConexion(metodo, ruta, e.message);
    } on http.ClientException catch (e) {
      throw await _sinConexion(metodo, ruta, e.message);
    }
    AppLog.net('$metodo $ruta -> ${resp.statusCode} (${reloj.elapsedMilliseconds} ms)');

    if (resp.statusCode == 401 && autenticado && !esReintento) {
      if (await _renovarUnaVez()) {
        return _enviar(metodo, ruta, cuerpo: cuerpo, cabeceras: cabeceras, autenticado: true, esReintento: true);
      }
      throw const RemoteFailure(TipoFallo.sesionExpirada, 'La sesion expiro. Inicie sesion nuevamente', status: 401);
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      if (resp.body.isEmpty) return null;
      try {
        return jsonDecode(utf8.decode(resp.bodyBytes));
      } on FormatException {
        AppLog.net('$metodo $ruta -> respuesta no es JSON');
        throw RemoteFailure(TipoFallo.respuestaInvalida, 'Respuesta invalida del servidor', status: resp.statusCode);
      }
    }
    throw _errorHttp(resp);
  }

  Future<RemoteFailure> _sinConexion(String metodo, String ruta, String detalle) async {
    final internet = await _hayInternet();
    AppLog.net('$metodo $ruta -> sin conexion (internet=$internet): $detalle');
    return internet
        ? const RemoteFailure(TipoFallo.servidorNoDisponible, 'El servidor no esta disponible')
        : const RemoteFailure(TipoFallo.sinRed, 'No hay conexion a Internet');
  }

  RemoteFailure _errorHttp(http.Response resp) {
    String? codigo;
    var mensaje = 'Error ${resp.statusCode} del servidor';
    try {
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is Map<String, dynamic>) {
        codigo = j['codigo'] as String?;
        mensaje = (j['mensaje'] as String?) ?? mensaje;
      }
    } catch (_) {
      // cuerpo no JSON (p. ej. pagina HTML de un proxy): se usa el mensaje generico
    }
    final s = resp.statusCode;
    final tipo = switch (s) {
      400 || 422 => TipoFallo.validacion,
      401 || 403 => TipoFallo.noAutorizado,
      404 => TipoFallo.noEncontrado,
      409 => TipoFallo.conflicto,
      502 || 503 || 504 => TipoFallo.servidorNoDisponible,
      _ when s >= 500 => TipoFallo.servidor,
      _ => TipoFallo.desconocido,
    };
    return RemoteFailure(tipo, mensaje, status: s, codigo: codigo);
  }

  /// Si varias peticiones reciben 401 a la vez, solo se hace un refresh.
  Future<bool> _renovarUnaVez() {
    return _refrescoEnCurso ??= _renovar().whenComplete(() => _refrescoEnCurso = null);
  }

  Future<bool> _renovar() async {
    final refresh = await _tokens.refreshToken();
    if (refresh == null) return false;
    try {
      final r = await _enviar('POST', '/auth/refresh', cuerpo: {'refresh_token': refresh}, autenticado: false);
      final m = r as Map<String, dynamic>;
      await _tokens.guardarTokens(m['access_token'] as String, m['refresh_token'] as String);
      AppLog.auth('token renovado');
      return true;
    } on RemoteFailure catch (f) {
      if (f.status == 401) {
        await _tokens.alExpirarSesion();
        return false;
      }
      rethrow; // problema de red: no se pierde la sesion
    }
  }
}
