import 'package:flutter/foundation.dart';

/// Registro de eventos (RNF10). Escribe en logcat (etiqueta "flutter") y guarda
/// las ultimas lineas en memoria para mostrarlas en la pantalla Estado.
/// Regla: NUNCA registrar tokens, contrasenas ni cuerpos completos de respuestas.
class AppLog {
  AppLog._();

  static const int _maximo = 200;
  static final ValueNotifier<List<String>> lineas = ValueNotifier<List<String>>(const []);

  static void auth(String mensaje) => _escribir('AUTH', mensaje);
  static void net(String mensaje) => _escribir('NET', mensaje);
  static void db(String mensaje) => _escribir('DB', mensaje);
  static void sync(String mensaje) => _escribir('SYNC', mensaje);
  static void ui(String mensaje) => _escribir('UI', mensaje);

  static void _escribir(String etiqueta, String mensaje) {
    final hora = DateTime.now().toIso8601String().substring(11, 23);
    final linea = '$hora [$etiqueta] ${_sanear(mensaje)}';
    debugPrint('CAMPUSLAB $linea');
    final nuevas = List<String>.of(lineas.value)..add(linea);
    if (nuevas.length > _maximo) {
      nuevas.removeRange(0, nuevas.length - _maximo);
    }
    lineas.value = nuevas;
  }

  /// Defensa extra: oculta cualquier cosa con forma de JWT.
  static String _sanear(String texto) =>
      texto.replaceAll(RegExp(r'eyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+'), '<token>');
}
