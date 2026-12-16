import '../../domain/contracts.dart';
import '../../domain/models.dart';
import 'api_client.dart';

/// Implementacion del contrato CampusApi sobre el ApiClient (docs/api/openapi.yaml).
class CampusApiImpl implements CampusApi {
  final ApiClient _api;
  CampusApiImpl(this._api);

  T _parsear<T>(T Function() f) {
    try {
      return f();
    } on RemoteFailure {
      rethrow;
    } catch (_) {
      // TypeError / FormatException: el JSON no cumple el contrato (RNF02)
      throw const RemoteFailure(TipoFallo.respuestaInvalida, 'El servidor envio datos con formato inesperado');
    }
  }

  List<Map<String, dynamic>> _lista(dynamic j) => (j as List).cast<Map<String, dynamic>>();

  @override
  Future<List<Equipo>> listarEquipos() async {
    final j = await _api.get('/equipos');
    return _parsear(() => _lista(j).map(Equipo.fromJson).toList());
  }

  @override
  Future<Equipo> obtenerEquipo(int id) async {
    final j = await _api.get('/equipos/$id');
    return _parsear(() => Equipo.fromJson(j as Map<String, dynamic>));
  }

  @override
  Future<List<Solicitud>> listarSolicitudes() async {
    final j = await _api.get('/solicitudes');
    return _parsear(() => _lista(j).map(Solicitud.fromJson).toList());
  }

  @override
  Future<Solicitud> crearSolicitud(NuevaSolicitud nueva, String idempotencyKey) async {
    final j = await _api.post('/solicitudes', cuerpo: nueva.toJson(), cabeceras: {'Idempotency-Key': idempotencyKey});
    return _parsear(() => Solicitud.fromJson(j as Map<String, dynamic>));
  }

  @override
  Future<Solicitud> cancelarSolicitud(int id) async {
    final j = await _api.patch('/solicitudes/$id/cancelar');
    return _parsear(() => Solicitud.fromJson(j as Map<String, dynamic>));
  }
}
