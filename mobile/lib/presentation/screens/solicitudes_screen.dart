import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/estado_conexion_banner.dart';
import '../widgets/formato.dart';
import '../widgets/ultima_actualizacion.dart';

/// Pantalla 4: Mis solicitudes (confirmadas, en cola y rechazadas) + cancelar solo en linea.
class SolicitudesScreen extends StatelessWidget {
  final AppController controller;
  const SolicitudesScreen({super.key, required this.controller});

  Future<void> _cancelar(BuildContext context, Solicitud s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: Text('Se cancelara la solicitud de ${s.cantidad} x ${s.equipoNombre}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Si, cancelar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await controller.cancelar(s);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cancelacion confirmada por el servidor')),
        );
      }
    } on RemoteFailure catch (f) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.cloud_off),
          title: const Text('No se pudo cancelar'),
          content: Text(f.esDeComunicacion || f.tipo == TipoFallo.sinRed
              ? 'Requiere conexion con el servidor. No se realizo ningun cambio; la solicitud sigue REGISTRADA.'
              : f.mensaje),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final lista = controller.solicitudes;
        return Column(
          children: [
            EstadoConexionBanner(controller: controller),
            UltimaActualizacion(fecha: controller.ultimaSolicitudes, sincronizando: controller.sincronizando),
            if (controller.pendientes > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('${controller.pendientes} solicitud(es) en cola sin confirmar',
                    style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.w600)),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => controller.sincronizar(forzar: true),
                child: lista.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 80),
                          Center(child: Text('Aun no tienes solicitudes.')),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: lista.length,
                        itemBuilder: (context, i) => _Tarjeta(
                          s: lista[i],
                          onCancelar: () => _cancelar(context, lista[i]),
                          onDescartar: () => controller.descartar(lista[i]),
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final Solicitud s;
  final VoidCallback onCancelar;
  final VoidCallback onDescartar;
  const _Tarjeta({required this.s, required this.onCancelar, required this.onDescartar});

  @override
  Widget build(BuildContext context) {
    final (String texto, Color color) = switch (s.estado) {
      EstadoSolicitud.registrada => ('REGISTRADA', Colors.green.shade700),
      EstadoSolicitud.cancelada => ('CANCELADA', Colors.grey.shade700),
      EstadoSolicitud.enCola => ('EN COLA - no confirmada', Colors.orange.shade800),
      EstadoSolicitud.rechazada => ('RECHAZADA', Theme.of(context).colorScheme.error),
      _ => (s.estado, Colors.blueGrey),
    };
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text('${s.cantidad} x ${s.equipoNombre}', style: Theme.of(context).textTheme.titleMedium),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
                child: Text(texto, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(s.confirmadaPorServidor ? 'Solicitud #${s.id} - ${fechaHora(s.creadoEn)}' : 'Creada en el telefono - ${fechaHora(s.creadoEn)}',
                style: Theme.of(context).textTheme.bodySmall),
            if (s.motivo.isNotEmpty) Text('Motivo: ${s.motivo}'),
            if (s.detalleError != null && !s.confirmadaPorServidor)
              Text('Detalle: ${s.detalleError}', style: Theme.of(context).textTheme.bodySmall),
            if (s.esCancelable || s.estado == EstadoSolicitud.rechazada)
              Align(
                alignment: Alignment.centerRight,
                child: s.esCancelable
                    ? TextButton.icon(onPressed: onCancelar, icon: const Icon(Icons.cancel_outlined), label: const Text('Cancelar'))
                    : TextButton.icon(onPressed: onDescartar, icon: const Icon(Icons.delete_outline), label: const Text('Descartar')),
              ),
          ],
        ),
      ),
    );
  }
}
