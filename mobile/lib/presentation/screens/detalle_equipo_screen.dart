import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/estado_conexion_banner.dart';
import '../widgets/formato.dart';

/// Pantalla 3: Detalle de equipo + solicitud de prestamo (online o EN COLA).
class DetalleEquipoScreen extends StatefulWidget {
  final AppController controller;
  final int equipoId;
  const DetalleEquipoScreen({super.key, required this.controller, required this.equipoId});

  @override
  State<DetalleEquipoScreen> createState() => _DetalleEquipoScreenState();
}

class _DetalleEquipoScreenState extends State<DetalleEquipoScreen> {
  bool _enviando = false;

  Equipo? _equipo() {
    for (final e in widget.controller.equipos) {
      if (e.id == widget.equipoId) return e;
    }
    return null;
  }

  Future<void> _solicitar(Equipo e) async {
    final datos = await showDialog<NuevaSolicitud>(
      context: context,
      builder: (_) => _DialogoSolicitud(equipo: e),
    );
    if (datos == null || !mounted) return;
    setState(() => _enviando = true);
    final r = await widget.controller.crearSolicitud(datos);
    if (!mounted) return;
    setState(() => _enviando = false);
    final color = switch (r.tipo) {
      TipoResultado.confirmada => Colors.green.shade700,
      TipoResultado.encolada => Colors.orange.shade800,
      TipoResultado.rechazada => Theme.of(context).colorScheme.error,
    };
    final titulo = switch (r.tipo) {
      TipoResultado.confirmada => 'Confirmada por el servidor',
      TipoResultado.encolada => 'EN COLA - NO confirmada',
      TipoResultado.rechazada => 'Rechazada',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: color,
      duration: const Duration(seconds: 6),
      content: Text('$titulo: ${r.mensaje}'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final e = _equipo();
        return Scaffold(
          appBar: AppBar(title: Text(e?.codigo ?? 'Equipo')),
          body: e == null
              ? const Center(child: Text('El equipo ya no esta en los datos guardados.'))
              : ListView(
                  children: [
                    EstadoConexionBanner(controller: widget.controller),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.nombre, style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, children: [
                            Chip(label: Text(e.categoria)),
                            Chip(label: Text(e.laboratorio)),
                          ]),
                          const SizedBox(height: 12),
                          Text(e.descripcion),
                          const Divider(height: 32),
                          _Fila('Stock disponible', '${e.stockDisponible} de ${e.stockTotal}'),
                          _Fila('Modificado en el servidor', fechaHora(e.actualizadoEn)),
                          _Fila('Datos guardados el', fechaHora(widget.controller.ultimaEquipos)),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: (_enviando || e.stockDisponible == 0) ? null : () => _solicitar(e),
                            icon: _enviando
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.add_task),
                            label: Text(e.stockDisponible == 0 ? 'Sin stock' : 'Solicitar prestamo'),
                          ),
                          if (!widget.controller.enLinea)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Sin servidor: la solicitud quedara EN COLA en el telefono y NO estara confirmada hasta reconectar.',
                                style: TextStyle(fontStyle: FontStyle.italic),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Fila extends StatelessWidget {
  final String etiqueta;
  final String valor;
  const _Fila(this.etiqueta, this.valor);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(etiqueta, style: Theme.of(context).textTheme.bodySmall)),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

class _DialogoSolicitud extends StatefulWidget {
  final Equipo equipo;
  const _DialogoSolicitud({required this.equipo});

  @override
  State<_DialogoSolicitud> createState() => _DialogoSolicitudState();
}

class _DialogoSolicitudState extends State<_DialogoSolicitud> {
  int _cantidad = 1;
  final _motivo = TextEditingController();

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maximo = widget.equipo.stockDisponible.clamp(1, 5);
    return AlertDialog(
      title: const Text('Solicitar prestamo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _cantidad,
            decoration: const InputDecoration(labelText: 'Cantidad'),
            items: [for (var i = 1; i <= maximo; i++) DropdownMenuItem(value: i, child: Text('$i'))],
            onChanged: (v) => setState(() => _cantidad = v ?? 1),
          ),
          TextField(
            controller: _motivo,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            NuevaSolicitud(
              equipoId: widget.equipo.id,
              equipoNombre: widget.equipo.nombre,
              cantidad: _cantidad,
              motivo: _motivo.text.trim(),
            ),
          ),
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
