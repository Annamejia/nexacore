import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notificaciones del sistema (pedidos nuevos de la tienda virtual, CA_M34_04).
class Notificaciones {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  /// Se llama al tocar la notificación (abre la pestaña de ventas).
  static void Function()? alTocar;

  static Future<void> iniciar() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (_) => alTocar?.call(),
      );
      _listo = true;
    } catch (_) {
      _listo = false;
    }
  }

  /// Android 13+ pide el permiso de notificaciones la primera vez.
  static Future<void> pedirPermiso() async {
    if (!_listo) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> mostrar(int id, String titulo, String cuerpo) async {
    if (!_listo) return;
    try {
      await _plugin.show(
        id: id,
        title: titulo,
        body: cuerpo,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'pedidos_web',
            'Pedidos de la tienda virtual',
            channelDescription: 'Aviso cuando un cliente hace un pedido nuevo',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }
}
