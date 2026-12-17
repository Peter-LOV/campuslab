import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/log/app_log.dart';
import '../../domain/models.dart';
import '../widgets/formato.dart';

/// Pantalla 5: Estado de sesion, conectividad, sincronizacion, registros y cierre de sesion.
class EstadoScreen extends StatelessWidget {
  final AppController controller;
  const EstadoScreen({super.key, required this.controller});

  Future<void> _cerrarSesion(BuildContext context) async {
    final pendientes = controller.pendientes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesion'),
        content: Text(
          'Se eliminaran las credenciales y TODOS los datos guardados en este telefono.'
          '${pendientes > 0 ? '\n\nATENCION: hay $pendientes solicitud(es) en cola sin enviar que se perderan.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cerrar sesion')),
        ],
      ),
    );
    if (ok == true) await controller.cerrarSesion();
  }

  Future<void> _sincronizar(BuildContext context) async {
    final fallo = await controller.sincronizar(forzar: true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(fallo == null ? 'Sincronizacion completa' : 'No se pudo sincronizar: ${fallo.mensaje}'),
    ));
  }

  String _textoEstado(EstadoConexion e) => switch (e) {
        EstadoConexion.enLinea => 'En linea (servidor disponible)',
        EstadoConexion.verificando => 'Verificando...',
        EstadoConexion.sinRed => 'Sin conexion a Internet',
        EstadoConexion.servidorNoDisponible => 'Internet OK, servidor NO disponible',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.sesion;
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text(s?.usuario.nombre ?? '-'),
                subtitle: Text('Usuario: ${s?.usuario.username ?? '-'}\nServidor: ${s?.servidor ?? '-'}'
                    '\nUltima autenticacion en linea: ${fechaHora(s?.ultimaAutenticacionEnLinea)}'),
                isThreeLine: true,
              ),
            ),
            Card(
              child: ValueListenableBuilder<EstadoConexion>(
                valueListenable: controller.conexion.estado,
                builder: (_, e, __) => ListTile(
                  leading: Icon(e == EstadoConexion.enLinea ? Icons.cloud_done : Icons.cloud_off),
                  title: const Text('Conectividad'),
                  subtitle: Text(_textoEstado(e)),
                  trailing: IconButton(
                    tooltip: 'Verificar ahora',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => controller.conexion.verificarAhora(),
                  ),
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sincronizacion', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text('Catalogo: ${fechaHora(controller.ultimaEquipos)} (${controller.equipos.length} equipos)'),
                    Text('Solicitudes: ${fechaHora(controller.ultimaSolicitudes)}'),
                    Text('Operaciones en cola: ${controller.pendientes}'),
                    if (controller.ultimoFallo != null)
                      Text('Ultimo error: ${controller.ultimoFallo!.mensaje}',
                          style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: controller.sincronizando ? null : () => _sincronizar(context),
                      icon: const Icon(Icons.sync),
                      label: Text(controller.sincronizando ? 'Sincronizando...' : 'Sincronizar ahora'),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.receipt_long),
                title: const Text('Registros (ultimos 40)'),
                children: [
                  ValueListenableBuilder<List<String>>(
                    valueListenable: AppLog.lineas,
                    builder: (_, lineas, __) {
                      final ultimas = lineas.reversed.take(40).toList();
                      return Padding(
                        padding: const EdgeInsets.all(8),
                        child: SelectableText(
                          ultimas.isEmpty ? '(sin registros)' : ultimas.join('\n'),
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => _cerrarSesion(context),
              icon: const Icon(Icons.logout),
              label: const Text('Cerrar sesion'),
            ),
          ],
        );
      },
    );
  }
}
