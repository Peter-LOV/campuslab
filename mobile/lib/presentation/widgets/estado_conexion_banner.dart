import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../domain/models.dart';

/// Banner de conectividad (RF08). Distingue "sin red" de "servidor no disponible".
class EstadoConexionBanner extends StatelessWidget {
  final AppController controller;
  const EstadoConexionBanner({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EstadoConexion>(
      valueListenable: controller.conexion.estado,
      builder: (context, estado, _) {
        final (Color? color, IconData icono, String texto) = switch (estado) {
          EstadoConexion.enLinea => (null, Icons.cloud_done, ''),
          EstadoConexion.verificando => (Colors.blueGrey, Icons.sync, 'Verificando conexion...'),
          EstadoConexion.sinRed => (Colors.orange.shade800, Icons.wifi_off, 'Sin conexion a Internet. Mostrando datos guardados.'),
          EstadoConexion.servidorNoDisponible =>
            (Colors.red.shade700, Icons.cloud_off, 'Servidor no disponible. Mostrando datos guardados.'),
        };
        if (color == null) return const SizedBox.shrink();
        return Material(
          color: color,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Icon(icono, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(texto, style: const TextStyle(color: Colors.white))),
                TextButton(
                  onPressed: () => controller.conexion.verificarAhora(),
                  child: const Text('Reintentar', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
