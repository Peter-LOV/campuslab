import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/log/app_log.dart';
import '../../domain/models.dart';
import 'local_store.dart';

/// Persistencia local en SQLite (RF05). Sobrevive a cerrar y reabrir la app.
class SqfliteLocalStore implements LocalStore {
  static const _nombreArchivo = 'campuslab.db';
  static const _version = 1;

  final Database _db;
  SqfliteLocalStore._(this._db);

  static Future<SqfliteLocalStore> abrir() async {
    final ruta = p.join(await getDatabasesPath(), _nombreArchivo);
    final db = await openDatabase(ruta, version: _version, onCreate: _crear);
    AppLog.db('base local abierta (v$_version)');
    return SqfliteLocalStore._(db);
  }

  static Future<void> _crear(Database db, int version) async {
    final lote = db.batch();
    lote.execute('''
      CREATE TABLE equipos(
        id INTEGER PRIMARY KEY,
        codigo TEXT NOT NULL,
        nombre TEXT NOT NULL,
        categoria TEXT NOT NULL,
        descripcion TEXT NOT NULL,
        laboratorio TEXT NOT NULL,
        stock_total INTEGER NOT NULL,
        stock_disponible INTEGER NOT NULL,
        actualizado_en TEXT NOT NULL
      )''');
    lote.execute('''
      CREATE TABLE solicitudes(
        id INTEGER PRIMARY KEY,
        idempotency_key TEXT NOT NULL,
        equipo_id INTEGER NOT NULL,
        equipo_nombre TEXT NOT NULL,
        cantidad INTEGER NOT NULL,
        motivo TEXT NOT NULL,
        estado TEXT NOT NULL,
        creado_en TEXT NOT NULL,
        actualizado_en TEXT NOT NULL
      )''');
    lote.execute('''
      CREATE TABLE outbox(
        clave TEXT PRIMARY KEY,
        tipo TEXT NOT NULL,
        datos TEXT NOT NULL,
        estado TEXT NOT NULL,
        intentos INTEGER NOT NULL DEFAULT 0,
        ultimo_error TEXT,
        creado_en TEXT NOT NULL
      )''');
    lote.execute('''
      CREATE TABLE sync_meta(
        recurso TEXT PRIMARY KEY,
        ultima_ok TEXT NOT NULL
      )''');
    await lote.commit(noResult: true);
    AppLog.db('esquema creado');
  }

  Future<void> _marcarSync(DatabaseExecutor tx, String recurso, DateTime cuando) => tx.insert(
        'sync_meta',
        {'recurso': recurso, 'ultima_ok': cuando.toUtc().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<List<Equipo>> equipos() async {
    final filas = await _db.query('equipos', orderBy: 'codigo');
    AppLog.db('consulta local equipos: ${filas.length}');
    return filas.map(Equipo.fromMap).toList();
  }

  @override
  Future<Equipo?> equipo(int id) async {
    final filas = await _db.query('equipos', where: 'id = ?', whereArgs: [id], limit: 1);
    return filas.isEmpty ? null : Equipo.fromMap(filas.first);
  }

  @override
  Future<void> reemplazarEquipos(List<Equipo> equipos, DateTime cuando) async {
    await _db.transaction((tx) async {
      await tx.delete('equipos');
      final lote = tx.batch();
      for (final e in equipos) {
        lote.insert('equipos', e.toMap());
      }
      await lote.commit(noResult: true);
      await _marcarSync(tx, 'equipos', cuando);
    });
    AppLog.db('equipos reemplazados: ${equipos.length}');
  }

  @override
  Future<List<Solicitud>> solicitudes() async {
    final filas = await _db.query('solicitudes', orderBy: 'creado_en DESC');
    return filas.map(Solicitud.fromMap).toList();
  }

  @override
  Future<void> reemplazarSolicitudes(List<Solicitud> solicitudes, DateTime cuando) async {
    await _db.transaction((tx) async {
      await tx.delete('solicitudes');
      final lote = tx.batch();
      for (final s in solicitudes) {
        lote.insert('solicitudes', s.toMap());
      }
      await lote.commit(noResult: true);
      await _marcarSync(tx, 'solicitudes', cuando);
    });
    AppLog.db('solicitudes reemplazadas: ${solicitudes.length}');
  }

  @override
  Future<void> guardarSolicitud(Solicitud solicitud) async {
    await _db.insert('solicitudes', solicitud.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<OperacionPendiente>> pendientes() async {
    final filas = await _db.query('outbox', orderBy: 'creado_en');
    return filas.map((f) {
      final d = jsonDecode(f['datos'] as String) as Map<String, dynamic>;
      return OperacionPendiente(
        clave: f['clave'] as String,
        tipo: f['tipo'] as String,
        datos: NuevaSolicitud(
          equipoId: d['equipo_id'] as int,
          equipoNombre: (d['equipo_nombre'] ?? '') as String,
          cantidad: d['cantidad'] as int,
          motivo: (d['motivo'] ?? '') as String,
        ),
        estado: f['estado'] as String,
        intentos: f['intentos'] as int,
        ultimoError: f['ultimo_error'] as String?,
        creadoEn: DateTime.parse(f['creado_en'] as String),
      );
    }).toList();
  }

  @override
  Future<void> encolar(OperacionPendiente op) async {
    await _db.insert('outbox', {
      'clave': op.clave,
      'tipo': op.tipo,
      'datos': jsonEncode({...op.datos.toJson(), 'equipo_nombre': op.datos.equipoNombre}),
      'estado': op.estado,
      'intentos': op.intentos,
      'ultimo_error': op.ultimoError,
      'creado_en': op.creadoEn.toUtc().toIso8601String(),
    });
    AppLog.db('operacion encolada ${op.tipo}');
  }

  @override
  Future<void> quitarPendiente(String clave) async {
    await _db.delete('outbox', where: 'clave = ?', whereArgs: [clave]);
  }

  @override
  Future<void> marcarPendiente(String clave, {required String estado, required int intentos, String? error}) async {
    await _db.update('outbox', {'estado': estado, 'intentos': intentos, 'ultimo_error': error},
        where: 'clave = ?', whereArgs: [clave]);
  }

  @override
  Future<DateTime?> ultimaSincronizacion(String recurso) async {
    final filas = await _db.query('sync_meta', where: 'recurso = ?', whereArgs: [recurso], limit: 1);
    return filas.isEmpty ? null : DateTime.parse(filas.first['ultima_ok'] as String);
  }

  @override
  Future<void> borrarTodo() async {
    await _db.transaction((tx) async {
      for (final t in ['equipos', 'solicitudes', 'outbox', 'sync_meta']) {
        await tx.delete(t);
      }
    });
    AppLog.db('datos locales eliminados (cierre de sesion)');
  }
}
