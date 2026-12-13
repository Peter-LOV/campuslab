/// Parametros globales de la app. Compartido por todas las partes (contrato base).
class AppConfig {
  AppConfig._();

  /// URL por defecto compilada en la APK: --dart-define=API_BASE_URL=http://IP:8000
  static const String apiBaseUrlPorDefecto =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');

  /// Tiempo maximo de cualquier peticion de datos (RNF06: tiempos finitos).
  static const Duration timeoutPeticion = Duration(seconds: 8);

  /// Tiempo maximo del chequeo /health.
  static const Duration timeoutSalud = Duration(seconds: 4);

  /// Cada cuanto se verifica la salud del servidor con la app en primer plano.
  static const Duration intervaloSalud = Duration(seconds: 15);

  /// No se vuelve a pedir un recurso al servidor si se actualizo hace menos de esto.
  static const Duration ttlRefresco = Duration(seconds: 60);

  /// Cuanto tiempo puede usarse la app sin volver a autenticarse en linea (RF06).
  static const Duration graciaOffline = Duration(days: 7);

  /// Host publico para distinguir "sin Internet" de "servidor caido".
  static const String hostVerificacionInternet = 'one.one.one.one';
}
