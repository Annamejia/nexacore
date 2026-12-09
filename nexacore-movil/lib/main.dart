import 'dart:async';
import 'package:flutter/material.dart';
import 'core/notificaciones.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Notificaciones.iniciar();
  runApp(const NexaCoreApp());
}

class NexaCoreApp extends StatelessWidget {
  const NexaCoreApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
            title: 'NexaCore',
            debugShowCheckedModeBanner: false,
            navigatorKey: navKey,
            theme: buildTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: mode,
            themeAnimationDuration: Duration.zero,
            // Cierre por inactividad: 30 minutos sin tocar la pantalla (CA_M01_06).
            builder: (context, child) =>
                _InactivityGuard(child: child ?? const SizedBox()),
            home: const StartupSplash(),
          ));
}

class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key});
  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (mounted)
        Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginScreen()));
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: NX.heroGradient),
          child: SafeArea(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: FadeTransition(
                  opacity:
                      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: .82, end: 1).animate(
                      CurvedAnimation(
                          parent: _controller, curve: Curves.easeOutBack),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/logo.png', width: 150, height: 150),
                        const SizedBox(height: 18),
                        const Text(
                          'NEXACORE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'TU ERP, UN PASO MÁS ALLÁ',
                          style: TextStyle(
                            color: NX.cyan,
                            fontSize: 10,
                            letterSpacing: 2.5,
                          ),
                        ),
                        const SizedBox(height: 34),
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: NX.cyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _InactivityGuard extends StatefulWidget {
  final Widget child;
  const _InactivityGuard({required this.child});
  @override
  State<_InactivityGuard> createState() => _InactivityGuardState();
}

class _InactivityGuardState extends State<_InactivityGuard> {
  static const _limite = Duration(minutes: 30);
  Timer? _t;
  Object? _sesion;

  // Solo un inicio o cierre de sesión reinicia el contador (no las recargas de datos).
  void _alCambiarStore() {
    if (!identical(store.sesion, _sesion)) {
      _sesion = store.sesion;
      _reset();
    }
  }

  void _reset() {
    _t?.cancel();
    if (store.sesion == null) return;
    _t = Timer(_limite, () {
      if (store.sesion != null)
        cerrarSesion(msg: 'Tu sesión se cerró por inactividad.');
    });
  }

  @override
  void initState() {
    super.initState();
    store.addListener(_alCambiarStore);
  }

  @override
  void dispose() {
    store.removeListener(_alCambiarStore);
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _reset(),
        child: widget.child,
      );
}
