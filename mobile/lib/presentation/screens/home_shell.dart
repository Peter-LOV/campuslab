import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import 'catalogo_screen.dart';
import 'estado_screen.dart';
import 'solicitudes_screen.dart';

/// Navegacion principal con barra inferior (Catalogo, Mis solicitudes, Estado).
class HomeShell extends StatefulWidget {
  final AppController controller;
  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indice = 0;
  static const _titulos = ['Catalogo de equipos', 'Mis solicitudes', 'Estado y sesion'];

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      appBar: AppBar(title: Text(_titulos[_indice])),
      body: IndexedStack(
        index: _indice,
        children: [
          CatalogoScreen(controller: c),
          SolicitudesScreen(controller: c),
          EstadoScreen(controller: c),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: c,
        builder: (context, _) => NavigationBar(
          selectedIndex: _indice,
          onDestinationSelected: (i) => setState(() => _indice = i),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Catalogo'),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: c.pendientes > 0,
                label: Text('${c.pendientes}'),
                child: const Icon(Icons.assignment_outlined),
              ),
              label: 'Solicitudes',
            ),
            const NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Estado'),
          ],
        ),
      ),
    );
  }
}
