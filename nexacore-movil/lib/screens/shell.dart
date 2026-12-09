import 'dart:async';
import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/notificaciones.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'auth.dart';
import 'compras.dart';
import 'dashboard.dart';
import 'perfil.dart';
import 'productos.dart';
import 'ventas.dart';

/// Pestaña activa (permite saltar de una pantalla a otra, p. ej. desde el dashboard).
final tabNotifier = ValueNotifier<int>(0);

/// Cierra la sesión y deja el Login como única ruta (CA_M04_03: el botón
/// "atrás" ya no devuelve a pantallas protegidas).
void cerrarSesion({String msg = 'Sesión cerrada correctamente.'}) {
  store.logout();
  tabNotifier.value = 0;
  navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = navKey.currentContext;
    if (ctx != null) snack(ctx, msg);
  });
}

/// Barra inferior del tablero: Inicio · Perfil · Productos · Ventas · Compras.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _pages = <Widget>[
    DashboardScreen(),
    PerfilScreen(),
    ProductosScreen(),
    VentasScreen(),
    ComprasScreen(),
  ];

  StreamSubscription<List<Venta>>? _avisos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Notificaciones.pedirPermiso();
    Notificaciones.alTocar = () => tabNotifier.value = 3;
    store.onSesionVencida = () => cerrarSesion(
        msg: 'Tu sesión venció. Ingresa de nuevo para continuar.');
    _avisos = store.nuevosPedidosWeb.stream.listen(_avisar);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _avisos?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al volver a la app se consulta de inmediato.
    if (state == AppLifecycleState.resumed) {
      store.recargar(silencioso: true).catchError((_) {});
    }
  }

  void _avisar(List<Venta> nuevos) {
    for (final v in nuevos) {
      Notificaciones.mostrar(v.id, 'Nuevo pedido de la tienda virtual',
          'Pedido #${v.id} · ${v.cliente.nombre} · ${money(v.total)}');
    }
    final ctx = navKey.currentContext;
    if (ctx == null) return;
    final v = nuevos.first;
    ScaffoldMessenger.of(ctx)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(nuevos.length == 1
            ? 'Nuevo pedido #${v.id} de la tienda virtual · ${v.cliente.nombre}'
            : '${nuevos.length} pedidos nuevos de la tienda virtual'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: NX.navy,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'VER',
          textColor: NX.cyan,
          onPressed: () => navKey.currentState?.push(MaterialPageRoute(
              builder: (_) => VentaDetalleScreen(v))),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: tabNotifier,
        builder: (context, i, _) => PopScope(
          // Fuera de Inicio, "atrás" vuelve a Inicio; en Inicio sale de la app (sin volver al login).
          canPop: i == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && i != 0) tabNotifier.value = 0;
          },
          child: Scaffold(
            body: IndexedStack(
              index: i,
              children: [
                for (var index = 0; index < _pages.length; index++)
                  HeroMode(
                    enabled: i == index,
                    child: _pages[index],
                  ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: i,
              onDestinationSelected: (v) => tabNotifier.value = v,
              height: 66,
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Inicio'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Perfil'),
                NavigationDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    selectedIcon: Icon(Icons.inventory_2),
                    label: 'Productos'),
                NavigationDestination(
                    icon: Icon(Icons.point_of_sale_outlined),
                    selectedIcon: Icon(Icons.point_of_sale),
                    label: 'Ventas'),
                NavigationDestination(
                    icon: Icon(Icons.shopping_cart_outlined),
                    selectedIcon: Icon(Icons.shopping_cart),
                    label: 'Compras'),
              ],
            ),
          ),
        ),
      );
}
