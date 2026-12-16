import '../../core/config.dart';
import '../../core/log/app_log.dart';
import '../../domain/contracts.dart';
import '../../domain/models.dart';
import '../local/local_store.dart';

/// Catalogo "cache first": la UI siempre lee SQLite; el servidor solo actualiza la cache.
class EquiposRepositoryImpl implements EquiposRepository {
  final LocalStore _local;
  final CampusApi _api;
  final DateTime Function() _reloj;

  EquiposRepositoryImpl(this._local, this._api, {DateTime Function()? reloj})
      : _reloj = reloj ?? DateTime.now;

  @override
  Future<List<Equipo>> listarLocal() => _local.equipos();

  @override
  Future<Equipo?> obtenerLocal(int id) => _local.equipo(id);

  @override
  Future<DateTime?> ultimaActualizacion() => _local.ultimaSincronizacion('equipos');

  @override
  Future<int> refrescar({bool forzar = false}) async {
    final ultima = await ultimaActualizacion();
    if (!forzar && ultima != null && _reloj().difference(ultima) < AppConfig.ttlRefresco) {
      AppLog.sync('equipos: cache reciente, no se pide al servidor');
      return -1;
    }
    AppLog.sync('equipos: solicitando al servidor');
    // Si esto lanza RemoteFailure, la cache local queda intacta (RNF08).
    final remotos = await _api.listarEquipos();
    await _local.reemplazarEquipos(remotos, _reloj().toUtc());
    AppLog.sync('equipos: ${remotos.length} actualizados');
    return remotos.length;
  }
}
