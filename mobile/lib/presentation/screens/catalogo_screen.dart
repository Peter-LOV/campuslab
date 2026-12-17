import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../widgets/estado_conexion_banner.dart';
import '../widgets/ultima_actualizacion.dart';
import 'detalle_equipo_screen.dart';

/// Pantalla 2: Catalogo de equipos (lectura local + refresco manual/automatico).
class CatalogoScreen extends StatefulWidget {
  final AppController controller;
  const CatalogoScreen({super.key, required this.controller});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  String _filtro = '';

  Future<void> _refrescar() async {
    final fallo = await widget.controller.sincronizar(forzar: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(fallo == null
          ? 'Catalogo actualizado desde el servidor'
          : 'No se pudo actualizar (${fallo.mensaje}). Se muestran los datos guardados.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final f = _filtro.toLowerCase();
        final lista = c.equipos
            .where((e) => f.isEmpty || e.nombre.toLowerCase().contains(f) || e.codigo.toLowerCase().contains(f))
            .toList();
        return Column(
          children: [
            EstadoConexionBanner(controller: c),
            UltimaActualizacion(fecha: c.ultimaEquipos, sincronizando: c.sincronizando),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar por nombre o codigo',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filtro = v),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refrescar,
                child: lista.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 80),
                          Icon(Icons.inventory_2_outlined, size: 56, color: Theme.of(context).colorScheme.outline),
                          const SizedBox(height: 12),
                          Text(
                            c.equipos.isEmpty
                                ? 'No hay datos guardados.\nConectate y desliza hacia abajo para descargar el catalogo.'
                                : 'Ningun equipo coincide con la busqueda.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: lista.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final e = lista[i];
                          final agotado = e.stockDisponible == 0;
                          return ListTile(
                            leading: CircleAvatar(
                              child: Text(e.codigo.length >= 2 ? e.codigo.substring(e.codigo.length - 2) : e.codigo),
                            ),
                            title: Text(e.nombre),
                            subtitle: Text('${e.codigo} - ${e.laboratorio}'),
                            trailing: Chip(
                              label: Text('${e.stockDisponible}/${e.stockTotal}'),
                              backgroundColor: agotado ? Theme.of(context).colorScheme.errorContainer : null,
                            ),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => DetalleEquipoScreen(controller: c, equipoId: e.id),
                            )),
                          );
                        },
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}
