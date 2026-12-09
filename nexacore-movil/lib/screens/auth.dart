import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'shell.dart';

/// Logo + nombre, como en la cabecera de la web.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Image.asset('assets/logo.png', width: 44, height: 44),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: 'Nexa', style: TextStyle(color: Colors.white)),
                      TextSpan(
                          text: 'Core',
                          style: TextStyle(color: Color(0xFF3B82F6))),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Text('Conecta con el siguiente nivel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Color(0xFF8FA3D6), fontSize: 10)),
              ]),
        ),
      ]);
}

/// Estructura común de las pantallas de acceso: hero oscuro + tarjeta blanca.
class AuthScaffold extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;
  const AuthScaffold(
      {super.key,
      required this.eyebrow,
      required this.title,
      required this.subtitle,
      required this.child,
      this.showBack = false});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: NX.navy,
        body: Container(
          decoration: const BoxDecoration(gradient: NX.heroGradient),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    if (showBack)
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.arrow_back,
                                            color: Colors.white),
                                        onPressed: () =>
                                            Navigator.maybePop(context),
                                      ),
                                    if (showBack) const SizedBox(width: 12),
                                    const Expanded(child: BrandHeader()),
                                    IconButton.filledTonal(
                                      tooltip: themeModeNotifier.value ==
                                              ThemeMode.dark
                                          ? 'Cambiar a modo claro'
                                          : 'Cambiar a modo oscuro',
                                      onPressed: () => themeModeNotifier.value =
                                          themeModeNotifier.value ==
                                                  ThemeMode.dark
                                              ? ThemeMode.light
                                              : ThemeMode.dark,
                                      icon: Icon(themeModeNotifier.value ==
                                              ThemeMode.dark
                                          ? Icons.light_mode_outlined
                                          : Icons.dark_mode_outlined),
                                    ),
                                  ]),
                                  const SizedBox(height: 28),
                                  Text(eyebrow,
                                      style: const TextStyle(
                                          color: NX.cyan,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.6)),
                                  const SizedBox(height: 8),
                                  Text(title,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          height: 1.1,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 8),
                                  Text(subtitle,
                                      style: const TextStyle(
                                          color: Color(0xFFA7B4DD),
                                          fontSize: 14)),
                                ]),
                          ),
                          Expanded(
                            child: Container(
                              padding:
                                  const EdgeInsets.fromLTRB(22, 24, 22, 20),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(28)),
                              ),
                              child: child,
                            ),
                          ),
                        ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  const Pill(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
              color: NX.pill, borderRadius: BorderRadius.circular(20)),
          child: Text(text,
              style: const TextStyle(
                  color: NX.blue,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3)),
        ),
      );
}

// ═══════════════════════════ LOGIN (HU_M01, HU_M03) ═══════════════════════════

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    final err = await store.login(_user.text, _pass.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const Shell()), (_) => false);
  }

  void _showAccessInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Acceso de administrador'),
        content: const Text(
            'Esta aplicación es exclusiva para administradores. Solicita tus credenciales al propietario del negocio.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => mode == ThemeMode.light
          ? _buildLightLogin(context)
          : _buildDarkLogin(context),
    );
  }

  Widget _buildDarkLogin(BuildContext context) {
    final emailBorder = OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: NX.cyan.withAlpha(190), width: 1.2));
    final passwordBorder = OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: NX.purple.withAlpha(220), width: 1.2));
    return Scaffold(
      body: Stack(children: [
        Container(decoration: const BoxDecoration(gradient: NX.heroGradient)),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _AuthBackdropPainter(dark: true)),
          ),
        ),
        Positioned(
            top: -80,
            right: -90,
            child: _GlowOrb(color: NX.purple.withAlpha(65), size: 250)),
        Positioned(
            bottom: -130,
            left: -110,
            child: _GlowOrb(color: NX.cyan.withAlpha(50), size: 300)),
        SafeArea(
            child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.all(22),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                            minHeight: constraints.maxHeight - 44),
                        child: Center(
                            child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: Container(
                            padding: const EdgeInsets.all(1.3),
                            decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                    colors: [NX.cyan, NX.blue, NX.purple],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight),
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                      color: NX.blue.withAlpha(55),
                                      blurRadius: 34,
                                      spreadRadius: 2)
                                ]),
                            child: Container(
                              padding:
                                  const EdgeInsets.fromLTRB(24, 20, 24, 20),
                              decoration: BoxDecoration(
                                  color: const Color(0xDB080D28),
                                  borderRadius: BorderRadius.circular(29)),
                              child: Form(
                                  key: _form,
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(children: [
                                          const Spacer(),
                                          IconButton.filledTonal(
                                              tooltip:
                                                  themeModeNotifier.value ==
                                                          ThemeMode.dark
                                                      ? 'Cambiar a modo claro'
                                                      : 'Cambiar a modo oscuro',
                                              onPressed: () =>
                                                  themeModeNotifier.value =
                                                      themeModeNotifier.value ==
                                                              ThemeMode.dark
                                                          ? ThemeMode.light
                                                          : ThemeMode.dark,
                                              icon: Icon(themeModeNotifier
                                                          .value ==
                                                      ThemeMode.dark
                                                  ? Icons.light_mode_outlined
                                                  : Icons.dark_mode_outlined))
                                        ]),
                                        Image.asset('assets/logo.png',
                                            width: 72, height: 72),
                                        const SizedBox(height: 10),
                                        const Text('Hola de nuevo',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 29,
                                                fontWeight: FontWeight.w800)),
                                        const SizedBox(height: 6),
                                        const Text(
                                            'Tu negocio, conectado al siguiente nivel.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: Color(0xFFB5C5EA),
                                                fontSize: 14)),
                                        const SizedBox(height: 28),
                                        TextFormField(
                                            controller: _user,
                                            keyboardType:
                                                TextInputType.emailAddress,
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 15),
                                            validator: (v) =>
                                                reqd(v, 'Ingresa tu correo'),
                                            decoration: InputDecoration(
                                                hintText: 'Correo electrónico',
                                                hintStyle: const TextStyle(
                                                    color: Color(0xFF8291B7)),
                                                prefixIcon: const Icon(
                                                    Icons.person_outline,
                                                    color: Color(0xFFB8C7E8)),
                                                filled: true,
                                                fillColor:
                                                    Colors.white.withAlpha(10),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 17),
                                                enabledBorder: emailBorder,
                                                focusedBorder: emailBorder.copyWith(
                                                    borderSide: const BorderSide(
                                                        color: NX.cyan,
                                                        width: 2)),
                                                errorBorder: emailBorder.copyWith(
                                                    borderSide: const BorderSide(
                                                        color: NX.danger)),
                                                focusedErrorBorder: emailBorder.copyWith(
                                                    borderSide: const BorderSide(color: NX.danger, width: 2)))),
                                        const SizedBox(height: 14),
                                        TextFormField(
                                            controller: _pass,
                                            obscureText: _hide,
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 15),
                                            validator: (v) =>
                                                v == null || v.isEmpty
                                                    ? 'Ingresa tu contraseña'
                                                    : null,
                                            decoration: InputDecoration(
                                                hintText: 'Contraseña',
                                                hintStyle: const TextStyle(
                                                    color: Color(0xFF8291B7)),
                                                prefixIcon: const Icon(
                                                    Icons.lock_outline,
                                                    color: Color(0xFFB8C7E8)),
                                                suffixIcon: IconButton(
                                                    icon: Icon(
                                                        _hide
                                                            ? Icons
                                                                .visibility_off_outlined
                                                            : Icons
                                                                .visibility_outlined,
                                                        color:
                                                            const Color(0xFFB8C7E8)),
                                                    onPressed: () => setState(() => _hide = !_hide)),
                                                filled: true,
                                                fillColor: Colors.white.withAlpha(10),
                                                contentPadding: const EdgeInsets.symmetric(vertical: 17),
                                                enabledBorder: passwordBorder,
                                                focusedBorder: passwordBorder.copyWith(borderSide: const BorderSide(color: NX.purple, width: 2)),
                                                errorBorder: passwordBorder.copyWith(borderSide: const BorderSide(color: NX.danger)),
                                                focusedErrorBorder: passwordBorder.copyWith(borderSide: const BorderSide(color: NX.danger, width: 2)))),
                                        if (_error != null) ...[
                                          const SizedBox(height: 14),
                                          Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                  color:
                                                      NX.danger.withAlpha(25),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                      color: NX.danger
                                                          .withAlpha(90))),
                                              child: Text(_error!,
                                                  style: const TextStyle(
                                                      color: Color(0xFFFFA8B3),
                                                      fontSize: 12.5))),
                                        ],
                                        const SizedBox(height: 22),
                                        GradientButton(
                                            label: 'Iniciar sesión',
                                            loading: _loading,
                                            borderRadius: 30,
                                            height: 56,
                                            gradient: NX.authGradient,
                                            onPressed: _submit),
                                        const SizedBox(height: 8),
                                        TextButton(
                                            onPressed: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        const RecuperarScreen())),
                                            child: const Text(
                                                '¿Olvidaste tu contraseña?',
                                                style: TextStyle(
                                                    color: Color(0xFFBBD9FF),
                                                    fontWeight:
                                                        FontWeight.w700))),
                                        const SizedBox(height: 10),
                                        _AuthDivider(dark: true),
                                        const SizedBox(height: 12),
                                        const Text('¿No tienes cuenta?',
                                            style: TextStyle(
                                                color: Color(0xFFB5C5EA),
                                                fontSize: 13)),
                                        const SizedBox(height: 8),
                                        _AccessButton(
                                          dark: true,
                                          onPressed: _showAccessInfo,
                                        ),
                                      ])),
                            ),
                          ),
                        )),
                      ),
                    ))),
      ]),
    );
  }

  Widget _buildLightLogin(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: const BorderSide(color: NX.blue, width: 1.4),
    );
    return Scaffold(
      body: Stack(children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF9FBFF), Color(0xFFEAF3FF), Color(0xFFF6ECFF)],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _AuthBackdropPainter(dark: false)),
          ),
        ),
        Positioned(
            top: -100,
            right: -70,
            child: _GlowOrb(color: NX.purple.withAlpha(30), size: 260)),
        Positioned(
            bottom: -130,
            left: -100,
            child: _GlowOrb(color: NX.cyan.withAlpha(32), size: 300)),
        SafeArea(
          child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight - 44),
                      child: Center(
                          child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Container(
                          padding: const EdgeInsets.all(1.4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [NX.cyan, NX.blue, NX.purple],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight),
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                  color: NX.blue.withAlpha(38),
                                  blurRadius: 35,
                                  spreadRadius: 1)
                            ],
                          ),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                            decoration: BoxDecoration(
                                color: const Color(0xF7FFFFFF),
                                borderRadius: BorderRadius.circular(29)),
                            child: Form(
                                key: _form,
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(children: [
                                        const Spacer(),
                                        IconButton.filledTonal(
                                          tooltip: 'Cambiar a modo oscuro',
                                          onPressed: () => themeModeNotifier
                                              .value = ThemeMode.dark,
                                          icon: const Icon(
                                              Icons.dark_mode_outlined),
                                        ),
                                      ]),
                                      Image.asset('assets/logo.png',
                                          width: 72, height: 72),
                                      const SizedBox(height: 10),
                                      const Text('Hola de nuevo',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              color: NX.navy,
                                              fontSize: 29,
                                              fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 6),
                                      const Text(
                                          'Nos alegra tenerte de vuelta.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              color: NX.muted, fontSize: 14)),
                                      const SizedBox(height: 28),
                                      TextFormField(
                                        controller: _user,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        style: const TextStyle(
                                            color: NX.navy, fontSize: 15),
                                        validator: (v) =>
                                            reqd(v, 'Ingresa tu correo'),
                                        decoration: InputDecoration(
                                          hintText: 'Correo electrónico',
                                          hintStyle: const TextStyle(
                                              color: Color(0xFF8291B7)),
                                          prefixIcon: const Icon(
                                              Icons.person_outline,
                                              color: NX.navy2),
                                          filled: true,
                                          fillColor:
                                              Colors.white.withAlpha(180),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 17),
                                          enabledBorder: border,
                                          focusedBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.purple, width: 2)),
                                          errorBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.danger)),
                                          focusedErrorBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.danger, width: 2)),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _pass,
                                        obscureText: _hide,
                                        style: const TextStyle(
                                            color: NX.navy, fontSize: 15),
                                        validator: (v) => v == null || v.isEmpty
                                            ? 'Ingresa tu contraseña'
                                            : null,
                                        decoration: InputDecoration(
                                          hintText: 'Contraseña',
                                          hintStyle: const TextStyle(
                                              color: Color(0xFF8291B7)),
                                          prefixIcon: const Icon(
                                              Icons.lock_outline,
                                              color: NX.navy2),
                                          suffixIcon: IconButton(
                                              icon: Icon(
                                                  _hide
                                                      ? Icons
                                                          .visibility_off_outlined
                                                      : Icons
                                                          .visibility_outlined,
                                                  color: NX.navy2),
                                              onPressed: () => setState(
                                                  () => _hide = !_hide)),
                                          filled: true,
                                          fillColor:
                                              Colors.white.withAlpha(180),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 17),
                                          enabledBorder: border,
                                          focusedBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.purple, width: 2)),
                                          errorBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.danger)),
                                          focusedErrorBorder: border.copyWith(
                                              borderSide: const BorderSide(
                                                  color: NX.danger, width: 2)),
                                        ),
                                      ),
                                      if (_error != null) ...[
                                        const SizedBox(height: 14),
                                        Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                                color: NX.danger.withAlpha(18),
                                                borderRadius:
                                                    BorderRadius.circular(12)),
                                            child: Text(_error!,
                                                style: const TextStyle(
                                                    color: NX.danger,
                                                    fontSize: 12.5))),
                                      ],
                                      const SizedBox(height: 22),
                                      GradientButton(
                                          label: 'Iniciar sesión',
                                          loading: _loading,
                                          borderRadius: 30,
                                          height: 56,
                                          gradient: NX.authGradient,
                                          onPressed: _submit),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) =>
                                                    const RecuperarScreen())),
                                        child: const Text(
                                            '¿Olvidaste tu contraseña?',
                                            style: TextStyle(
                                                color: NX.blue,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                      const SizedBox(height: 10),
                                      const _AuthDivider(dark: false),
                                      const SizedBox(height: 12),
                                      const Text('¿No tienes cuenta?',
                                          style: TextStyle(
                                              color: NX.muted, fontSize: 13)),
                                      const SizedBox(height: 8),
                                      _AccessButton(
                                        dark: false,
                                        onPressed: _showAccessInfo,
                                      ),
                                    ])),
                          ),
                        ),
                      )),
                    ),
                  )),
        ),
      ]),
    );
  }
}

class _AuthDivider extends StatelessWidget {
  final bool dark;
  const _AuthDivider({required this.dark});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child:
                Divider(color: dark ? Colors.white24 : NX.blue.withAlpha(45))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.auto_awesome, size: 16, color: NX.cyan),
        ),
        Expanded(
            child: Divider(
                color:
                    dark ? NX.purple.withAlpha(90) : NX.purple.withAlpha(45))),
      ]);
}

class _AccessButton extends StatelessWidget {
  final bool dark;
  final VoidCallback onPressed;
  const _AccessButton({required this.dark, required this.onPressed});

  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        padding: const EdgeInsets.all(1.3),
        decoration: BoxDecoration(
          gradient: NX.authGradient,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Material(
          color: dark ? const Color(0xFF0B1030) : const Color(0xFFF9FAFF),
          borderRadius: BorderRadius.circular(27),
          child: InkWell(
            borderRadius: BorderRadius.circular(27),
            onTap: onPressed,
            child: Center(
              child: Text(
                'Solicitar acceso',
                style: TextStyle(
                  color: dark ? NX.cyan : NX.blue,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
}

class _AuthBackdropPainter extends CustomPainter {
  final bool dark;
  const _AuthBackdropPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * .68, h * .31)
      ..lineTo(w * .68, h * .64)
      ..lineTo(w * .91, h * .38)
      ..lineTo(w * .91, h * .70);
    final bounds = Rect.fromLTWH(w * .65, h * .28, w * .34, h * .44);
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? [NX.cyan.withAlpha(220), NX.blue, NX.purple.withAlpha(240)]
          : [
              NX.sky.withAlpha(95),
              NX.blue.withAlpha(65),
              NX.purple.withAlpha(90)
            ],
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = dark ? 22 : 34
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, dark ? 22 : 28)
        ..shader = gradient.createShader(bounds),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = dark ? 5 : 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = gradient.createShader(bounds),
    );

    final horizon = h * .73;
    if (dark) {
      final floorPaint = Paint()
        ..strokeWidth = 1
        ..color = NX.cyan.withAlpha(75);
      for (var i = 0; i < 6; i++) {
        final t = i / 5;
        final y = horizon + (h - horizon) * t * t;
        canvas.drawLine(Offset(0, y), Offset(w, y), floorPaint);
      }
      final floorGlow = Paint()
        ..shader = RadialGradient(
          colors: [NX.blue.withAlpha(70), Colors.transparent],
        ).createShader(Rect.fromCircle(
          center: Offset(w * .76, horizon),
          radius: w * .45,
        ));
      canvas.drawRect(
          Rect.fromLTWH(0, horizon - 45, w, h - horizon + 45), floorGlow);
    } else {
      final accent = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = NX.sky.withAlpha(28);
      final wave = Path()
        ..moveTo(0, h * .63)
        ..cubicTo(w * .24, h * .48, w * .34, h * .84, w * .61, h * .74)
        ..cubicTo(w * .78, h * .68, w * .88, h * .53, w, h * .47);
      canvas.drawPath(wave, accent);
    }
  }

  @override
  bool shouldRepaint(covariant _AuthBackdropPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowOrb({required this.color, required this.size});
  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: color, blurRadius: 100, spreadRadius: 36)
          ])));
}

class RecuperarScreen extends StatefulWidget {
  const RecuperarScreen({super.key});
  @override
  State<RecuperarScreen> createState() => _RecuperarScreenState();
}

class _RecuperarScreenState extends State<RecuperarScreen> {
  int _step = 0;
  final _user = TextEditingController();
  final _k1 = GlobalKey<FormState>();
  final _k3 = GlobalKey<FormState>();
  final _codes = List.generate(6, (_) => TextEditingController());
  final _nodes = List.generate(6, (_) => FocusNode());
  final _p1 = TextEditingController();
  final _p2 = TextEditingController();
  String? _codeError;
  String? _userError;
  bool _busy = false;

  bool get _codeComplete => _codes.every((c) => c.text.length == 1);

  String get _codigo => _codes.map((c) => c.text).join();

  String _mensajeEnvio(String via) => via == 'correo'
      ? 'Enviamos un código de 6 dígitos a tu correo.'
      : 'Código generado. El servidor aún no tiene correo configurado: pídelo al administrador del sistema (aparece en el registro del servidor).';

  Future<void> _enviar() async {
    setState(() => _userError = null);
    if (!_k1.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final via = await store.enviarCodigo(_user.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = 1;
      });
      snack(context, _mensajeEnvio(via));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _userError = '$e';
      });
    }
  }

  Future<void> _validar() async {
    setState(() => _busy = true);
    try {
      await store.validarCodigo(_user.text, _codigo);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _codeError = null;
        _step = 2;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _codeError = '$e';
        });
      }
    }
  }

  Future<void> _reenviar() async {
    try {
      final via = await store.enviarCodigo(_user.text);
      for (final c in _codes) {
        c.clear();
      }
      if (!mounted) return;
      setState(() => _codeError = null);
      _nodes.first.requestFocus();
      snack(context, 'Código reenviado. ${_mensajeEnvio(via)}');
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
  }

  Future<void> _actualizar() async {
    if (!_k3.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await store.actualizarPassword(_user.text, _codigo, _p1.text, _p2.text);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        snack(context, '$e', error: true);
      }
      return;
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
    // El SnackBar se muestra en el nuevo Scaffold tras el cambio de ruta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = navKey.currentContext;
      if (ctx != null)
        snack(ctx,
            'Contraseña actualizada correctamente. Ya puedes iniciar sesión.');
    });
  }

  @override
  void dispose() {
    _user.dispose();
    _p1.dispose();
    _p2.dispose();
    for (final c in _codes) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Recuperar clave',
      'Verifica tu código',
      'Nueva contraseña'
    ];
    const subs = [
      'Ingresa tu usuario y te enviaremos un código de verificación.',
      'Escribe el código de 6 dígitos que enviamos a tu correo.',
      'Crea una contraseña nueva para tu cuenta.',
    ];
    return AuthScaffold(
      showBack: true,
      eyebrow: 'PASO ${_step + 1} DE 3',
      title: titles[_step],
      subtitle: subs[_step],
      child: switch (_step) { 0 => _paso1(), 1 => _paso2(), _ => _paso3() },
    );
  }

  Widget _paso1() => Form(
        key: _k1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NxField(
            label: 'Ingresar usuario',
            controller: _user,
            hint: 'nombre@correo.com',
            keyboard: TextInputType.emailAddress,
            validator: (v) => reqd(v, 'Ingresa tu usuario'),
          ),
          if (_userError != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_userError!,
                    style: const TextStyle(
                        color: NX.danger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600))),
          GradientButton(
              label: 'Recuperar clave', loading: _busy, onPressed: _enviar),
        ]),
      );

  Widget _paso2() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            6,
            (i) => SizedBox(
              width: 46,
              child: TextField(
                controller: _codes[i],
                focusNode: _nodes[i],
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                maxLength: 1,
                inputFormatters: [onlyDigits],
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(vertical: 14)),
                onChanged: (v) {
                  if (v.isNotEmpty && i < 5) _nodes[i + 1].requestFocus();
                  if (v.isEmpty && i > 0) _nodes[i - 1].requestFocus();
                  setState(() => _codeError = null);
                },
              ),
            ),
          ),
        ),
        if (_codeError != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_codeError!,
                  style: const TextStyle(
                      color: NX.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600))),
        const SizedBox(height: 22),
        GradientButton(
            label: 'Validar',
            loading: _busy,
            onPressed: _codeComplete ? _validar : null),
        const SizedBox(height: 6),
        Center(
            child: TextButton(
                onPressed: _reenviar,
                child: const Text('Solicitar un código nuevo',
                    style: TextStyle(
                        color: NX.blue, fontWeight: FontWeight.w700)))),
        const Center(
            child: Text('El código tiene una vigencia de 30 minutos.',
                style: TextStyle(color: NX.muted, fontSize: 11))),
      ]);

  Widget _paso3() => Form(
        key: _k3,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NxField(
              label: 'Ingresar nueva contraseña',
              controller: _p1,
              obscure: true,
              hint: '10 a 20 caracteres, con un carácter especial',
              validator: validPassword),
          NxField(
            label: 'Confirmar contraseña',
            controller: _p2,
            obscure: true,
            hint: 'Repite la contraseña',
            validator: (v) => (v == null || v.isEmpty)
                ? 'Campo obligatorio'
                : (v != _p1.text ? 'Las contraseñas no coinciden' : null),
          ),
          GradientButton(
              label: 'Actualizar', loading: _busy, onPressed: _actualizar),
        ]),
      );
}
