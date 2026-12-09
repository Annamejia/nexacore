import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'shell.dart';

/// Perfil del administrador (HU_M04, HU_M05).
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});
  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _apellido = TextEditingController();
  final _correo = TextEditingController();
  final _tel = TextEditingController();
  bool _editando = false;

  void _cargar() {
    final u = store.sesion;
    if (u == null) return;
    _nombre.text = u.nombres;
    _apellido.text = u.apellidos;
    _correo.text = u.correo;
    _tel.text = u.telefono;
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final ok = await guardar(
        context,
        () => store.guardarPerfil(_nombre.text, _apellido.text,
            _correo.text.trim(), _tel.text.trim()),
        exito: 'Tus datos se actualizaron correctamente.');
    if (ok && mounted) setState(() => _editando = false);
  }

  String? _soloLetras(String? v) {
    final e = reqd(v);
    if (e != null) return e;
    return RegExp(r"^[A-Za-zÁÉÍÓÚáéíóúÑñÜü' ]+$").hasMatch(v!.trim())
        ? null
        : 'Solo puede tener letras';
  }

  void _editar() {
    _cargar();
    setState(() => _editando = true);
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, 'Cerrar sesión', '¿Seguro que quieres cerrar tu sesión?', ok: 'Cerrar sesión', danger: true);
    if (ok) cerrarSesion();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final u = store.sesion;
          if (u == null) return const SizedBox();
          return Scaffold(
            appBar: AppBar(
              title: const Text('Perfil'),
            ),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: NX.heroGradient, borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(gradient: NX.gradient, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(u.nombre.isEmpty ? '?' : u.nombre[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(u.nombre, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(u.rol, style: const TextStyle(color: NX.cyan, fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              if (!_editando)
                NxCard(
                  child: Column(children: [
                    _ProfileInfo(
                      icon: Icons.person_outline,
                      label: 'Nombre',
                      value: u.nombre,
                    ),
                    _ProfileInfo(
                      icon: Icons.email_outlined,
                      label: 'Correo electrónico',
                      value: u.correo,
                    ),
                    _ProfileInfo(
                      icon: Icons.phone_outlined,
                      label: 'Teléfono',
                      value: u.telefono,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _editar,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar datos'),
                      ),
                    ),
                  ]),
                )
              else
                NxCard(
                  child: Form(
                    key: _form,
                    child: Column(children: [
                      NxField(label: 'Nombres', controller: _nombre, validator: _soloLetras),
                      NxField(label: 'Apellidos', controller: _apellido, validator: _soloLetras),
                      NxField(label: 'Correo electrónico', controller: _correo, keyboard: TextInputType.emailAddress, validator: validEmail),
                      NxField(label: 'Teléfono', controller: _tel, keyboard: TextInputType.phone, formatters: [onlyDigits], validator: (v) => reqd(v) ?? ((v!.length < 7 || v.length > 12) ? 'Entre 7 y 12 dígitos' : null)),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () => setState(() => _editando = false), child: const Text('Cancelar'))),
                        const SizedBox(width: 10),
                        Expanded(child: GradientButton(label: 'Guardar', onPressed: _guardar)),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: NX.danger, side: const BorderSide(color: NX.danger), minimumSize: const Size.fromHeight(50)),
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Cerrar sesión'),
              ),
              const SizedBox(height: 18),
              Center(child: Text('NexaCore móvil · v1.0.0 · Conectado a ${Api.base.replaceFirst('https://', '')}', style: const TextStyle(color: NX.muted, fontSize: 11))),
            ]),
          );
        },
      );
}

class _ProfileInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Icon(icon, color: NX.blue, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: NX.muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ]),
      );
}
