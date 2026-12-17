import 'package:flutter/material.dart';

import 'formato.dart';

/// Muestra la ultima actualizacion confirmada por el servidor (RF10).
class UltimaActualizacion extends StatelessWidget {
  final DateTime? fecha;
  final bool sincronizando;
  const UltimaActualizacion({super.key, required this.fecha, required this.sincronizando});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Icon(Icons.history, size: 16, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Ultima actualizacion del servidor: ${fechaHora(fecha)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (sincronizando) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    );
  }
}
