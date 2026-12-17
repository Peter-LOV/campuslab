import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../domain/models.dart';
import '../widgets/estado_conexion_banner.dart';

/// Pantalla 1: Login con servidor configurable (RF03).
class LoginScreen extends StatefulWidget {
  final AppController controller;
  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _servidor = TextEditingController();
  final _usuario = TextEditingController();
  final _clave = TextEditingController();
  bool _cargando = false;
  bool _verClave = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller.servidorGuardado().then((s) {
      if (mounted && _servidor.text.isEmpty) _servidor.text = s;
    });
  }

  @override
  void dispose() {
    _servidor.dispose();
    _usuario.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await widget.controller.iniciarSesion(_servidor.text, _usuario.text, _clave.text);
    } on RemoteFailure catch (f) {
      final texto = switch (f.tipo) {
        TipoFallo.sinRed => 'Sin conexion a Internet. El primer inicio de sesion requiere conexion.',
        TipoFallo.servidorNoDisponible || TipoFallo.tiempoAgotado =>
          'No se pudo contactar al servidor. Revisa la URL y que el backend este encendido.',
        _ => f.mensaje,
      };
      if (mounted) setState(() => _error = texto);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aviso = widget.controller.avisoLogin;
    return Scaffold(
      appBar: AppBar(title: const Text('CampusLab - Iniciar sesion')),
      body: Column(
        children: [
          EstadoConexionBanner(controller: widget.controller),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.science_outlined, size: 72),
                    const SizedBox(height: 8),
                    Text('Prestamo de equipos de laboratorio',
                        textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 24),
                    if (aviso != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(aviso, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ),
                    TextFormField(
                      controller: _servidor,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Servidor',
                        hintText: 'http://192.168.1.10:8000',
                        prefixIcon: Icon(Icons.dns_outlined),
                      ),
                      validator: (v) => (v == null || !v.trim().startsWith('http')) ? 'Debe iniciar con http:// o https://' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _usuario,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Usuario', prefixIcon: Icon(Icons.person_outline)),
                      validator: (v) => (v == null || v.trim().length < 3) ? 'Minimo 3 caracteres' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _clave,
                      obscureText: !_verClave,
                      decoration: InputDecoration(
                        labelText: 'Contrasena',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_verClave ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _verClave = !_verClave),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? 'Requerida' : null,
                      onFieldSubmitted: (_) => _entrar(),
                    ),
                    const SizedBox(height: 20),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ),
                    FilledButton.icon(
                      onPressed: _cargando ? null : _entrar,
                      icon: _cargando
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.login),
                      label: Text(_cargando ? 'Conectando...' : 'Entrar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
