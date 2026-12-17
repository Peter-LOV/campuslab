import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'application/app_controller.dart';
import 'core/net/connectivity_monitor.dart';
import 'core/session/session_store.dart';
import 'data/local/sqflite_local_store.dart';
import 'data/remote/api_client.dart';
import 'data/remote/auth_service.dart';
import 'data/remote/campus_api_impl.dart';
import 'data/repositories/equipos_repository_impl.dart';
import 'data/repositories/solicitudes_repository_impl.dart';
import 'presentation/screens/home_shell.dart';
import 'presentation/screens/login_screen.dart';

/// Composicion de dependencias: une las partes B (datos locales), C (remoto/sesion) y D (UI).
/// Solo abre SQLite y lee preferencias: nada depende de la red.
Future<AppController> crearControlador() async {
  final store = await SqfliteLocalStore.abrir();
  final sesion = SessionStore();
  sesion.servidorActual = await sesion.servidorPreferido();
  final cliente = http.Client();
  final api = ApiClient(cliente, sesion, () => sesion.servidorActual);
  final campus = CampusApiImpl(api);
  return AppController(
    auth: AuthService(api, sesion, store),
    conexion: ConnectivityMonitor(Connectivity(), cliente, () => sesion.servidorActual, hayInternetPorDns),
    equiposRepo: EquiposRepositoryImpl(store, campus),
    solicitudesRepo: SolicitudesRepositoryImpl(store, campus),
  );
}

class CampusLabApp extends StatefulWidget {
  final AppController controller;
  const CampusLabApp({super.key, required this.controller});

  @override
  State<CampusLabApp> createState() => _CampusLabAppState();
}

class _CampusLabAppState extends State<CampusLabApp> with WidgetsBindingObserver {
  final _navegador = GlobalKey<NavigatorState>();
  FaseApp? _faseAnterior;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_alCambiarFase);
    widget.controller.arrancar();
  }

  void _alCambiarFase() {
    final fase = widget.controller.fase;
    if (fase != _faseAnterior && fase == FaseApp.sinSesion) {
      // Si la sesion termina con un detalle abierto, se vuelve a la raiz (login).
      _navegador.currentState?.popUntil((r) => r.isFirst);
    }
    _faseAnterior = fase;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.alVolverAPrimerPlano();
    } else if (state == AppLifecycleState.paused) {
      widget.controller.alPasarASegundoPlano();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_alCambiarFase);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return MaterialApp(
      title: 'CampusLab',
      navigatorKey: _navegador,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: ListenableBuilder(
        listenable: c,
        builder: (context, _) => switch (c.fase) {
          FaseApp.iniciando => const Scaffold(body: Center(child: CircularProgressIndicator())),
          FaseApp.sinSesion => LoginScreen(controller: c),
          FaseApp.conSesion => HomeShell(controller: c),
        },
      ),
    );
  }
}

/// Se muestra solo si la base local no puede abrirse (evita pantalla en blanco).
class ErrorInicioApp extends StatelessWidget {
  const ErrorInicioApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No se pudo abrir el almacenamiento local de CampusLab.\nCierra la app y vuelve a abrirla; si persiste, reinstalala.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
}
