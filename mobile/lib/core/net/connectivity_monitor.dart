import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/contracts.dart';
import '../../domain/models.dart';
import '../config.dart';
import '../log/app_log.dart';

/// Combina el estado de la red del dispositivo con la salud del backend (RF08, P03, P09).
/// "Tener Internet no significa que el servidor este disponible".
class ConnectivityMonitor implements ConnectivityStatus {
  final Connectivity _connectivity;
  final http.Client _http;
  final String Function() _base;
  final Future<bool> Function() _hayInternet;
  final ValueNotifier<EstadoConexion> _estado = ValueNotifier(EstadoConexion.verificando);

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _timer;
  Future<EstadoConexion>? _enCurso;

  ConnectivityMonitor(this._connectivity, this._http, this._base, this._hayInternet);

  @override
  ValueListenable<EstadoConexion> get estado => _estado;

  @override
  void iniciar() {
    _sub ??= _connectivity.onConnectivityChanged.listen((redes) {
      AppLog.net('cambio de red: ${redes.map((r) => r.name).join(',')}');
      verificarAhora();
    });
    _timer ??= Timer.periodic(AppConfig.intervaloSalud, (_) => verificarAhora());
    verificarAhora();
  }

  @override
  void detener() {
    _sub?.cancel();
    _sub = null;
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<EstadoConexion> verificarAhora() => _enCurso ??= _verificar().whenComplete(() => _enCurso = null);

  Future<EstadoConexion> _verificar() async {
    var nuevo = EstadoConexion.servidorNoDisponible;
    try {
      final redes = await _connectivity.checkConnectivity();
      if (redes.isEmpty || redes.every((r) => r == ConnectivityResult.none)) {
        nuevo = EstadoConexion.sinRed;
      } else {
        nuevo = await _saludServidor() ? EstadoConexion.enLinea : await _sinServidor();
      }
    } catch (e) {
      AppLog.net('error verificando conectividad: ${e.runtimeType}');
      nuevo = await _sinServidor();
    }
    if (nuevo != _estado.value) {
      AppLog.net('estado de conexion: ${_estado.value.name} -> ${nuevo.name}');
      _estado.value = nuevo;
    }
    return nuevo;
  }

  Future<bool> _saludServidor() async {
    try {
      final r = await _http.get(Uri.parse('${_base()}/health')).timeout(AppConfig.timeoutSalud);
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<EstadoConexion> _sinServidor() async =>
      await _hayInternet() ? EstadoConexion.servidorNoDisponible : EstadoConexion.sinRed;
}
