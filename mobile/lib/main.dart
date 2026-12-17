import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'app.dart';
import 'core/log/app_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // RNF02: ningun error no controlado debe cerrar la app sin registro.
  FlutterError.onError = (detalle) {
    AppLog.ui('error de interfaz: ${detalle.exceptionAsString()}');
    FlutterError.presentError(detalle);
  };
  PlatformDispatcher.instance.onError = (error, _) {
    AppLog.ui('error no controlado: ${error.runtimeType}');
    return true;
  };

  try {
    final controller = await crearControlador();
    runApp(CampusLabApp(controller: controller));
  } catch (e) {
    AppLog.db('fallo al iniciar: ${e.runtimeType}');
    runApp(const ErrorInicioApp());
  }
}
