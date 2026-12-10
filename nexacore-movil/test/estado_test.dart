import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexacore_movil/core/models.dart';
import 'package:nexacore_movil/core/store.dart';
import 'package:nexacore_movil/screens/pickers.dart';

/// Respuesta mínima de GET /api/estado con la forma real de la API.
Map<String, dynamic> estadoDePrueba() => {
      'kind': 'staff',
      'iva': 0,
      'categoria': [
        {'id_categoria': 1, 'nombre': 'Periféricos'}
      ],
      'estado_pedido': [],
      'producto': [
        {
          'id_producto': 7,
          'id_categoria': 1,
          'codigo_barra': '7701234500011',
          'nombre': 'Mouse inalámbrico',
          'descripcion': 'Mouse',
          'stock_min': 5,
          'stock_max': 60,
          'existencia_actual': 3,
          'precio_compra': '38000.00',
          'precio_venta': '59000.00',
          'estado': 'Activo'
        }
      ],
      'galeria_fotos': [
        {'id_producto': 7, 'url_imagen': '/Products/mouse.png'}
      ],
      'cliente': [
        {
          'id_cliente': 2,
          'primer_nombre': 'Laura',
          'primer_apellido': 'Gómez',
          'documento': '1037612345',
          'telefono': '3104567890',
          'canal_contacto': 'WhatsApp',
          'departamento': 'Antioquia',
          'municipio': 'Medellín',
          'estado': 'Activo'
        }
      ],
      'pedido': [
        {
          'id_pedido': 10,
          'id_estado_pedido': 3,
          'id_cliente': 2,
          'id_usuario': 1,
          'fecha_pedido': '2026-12-01T15:00:00.000Z',
          'direccion_envio': 'Calle 1',
          'metodo_pago': 'Nequi',
          'iva': '0.00',
          'origen': 'App móvil'
        },
        {
          'id_pedido': 11,
          'id_estado_pedido': 1,
          'id_cliente': 2,
          'fecha_pedido': '2026-12-02T15:00:00.000Z',
          'direccion_envio': 'Calle 1',
          'metodo_pago': 'PSE',
          'iva': '0.00',
          'origen': 'Tienda virtual',
          'comprobante_pago': 'pedido-11.pdf',
          'stock_descontado': false
        }
      ],
      'detalle_pedido': [
        {
          'id_pedido': 10,
          'id_producto': 7,
          'cantidad': 2,
          'precio_unitario': '59000.00',
          'iva_producto': '0.00'
        }
      ],
      'detalle_devolucion': [],
      'proveedor': [
        {
          'id_proveedor': 1,
          'razon_social': 'TechMayor',
          'numero_documento': '900123',
          'estado': 'Activo'
        }
      ],
      'compra': [
        {
          'id_compra': 4,
          'id_proveedor': 1,
          'fecha_compra': '2026-12-01T12:00:00.000Z',
          'estado': 'Registrada',
          'iva': '1672.00'
        }
      ],
      'compra_producto': [
        {
          'id_compra': 4,
          'id_producto': 7,
          'cantidad': 8,
          'precio_unitario': '1100.00',
          'iva_producto': '1672.00'
        }
      ],
      'movimiento_inventario': [
        {
          'id_producto': 7,
          'fecha': '2026-12-01T15:00:00.000Z',
          'tipo': 'Salida',
          'cantidad': -2,
          'detalle': 'Pedido #10'
        }
      ],
      'historial_estado': [
        {
          'entidad': 'pedido',
          'id_registro': 10,
          'estado': 'Entregado',
          'fecha': '2026-12-01T16:00:00.000Z',
          'id_usuario': 1,
          'detalle': null
        }
      ],
      'usuario': [
        {'id_usuario': 1, 'primer_nombre': 'Admin', 'primer_apellido': 'NexaCore'}
      ],
    };

void main() {
  test('convierte /api/estado en los modelos de la app', () {
    final s = AppStore();
    // Igual que llega por HTTP (pasa por JSON).
    s.aplicarEstado(jsonDecode(jsonEncode(estadoDePrueba())));

    final p = s.productos.single;
    expect(p.precioVenta, 59000);
    expect(p.fotoUrl, '/Products/mouse.png');
    expect(p.stockBajo, isTrue);
    expect(p.movimientos.single.cantidad, 2); // salida en positivo
    expect(s.alertasStock.map((e) => e.id), [7]);

    final pos = s.ventaPorId(10)!;
    expect(pos.estado, 'Finalizada'); // Entregado → Finalizada
    expect(pos.esVentaWeb, isFalse);
    expect(pos.total, 118000);
    expect(pos.responsable, 'Admin NexaCore');
    expect(pos.historial.single.estado, 'Finalizada');

    final web = s.ventaPorId(11)!;
    expect(web.pendienteAprobacion, isTrue);
    expect(web.tieneComprobante, isTrue);
    expect(s.ventasWebPendientes, 1);
    expect(web.stockDescontado, isFalse); // se descuenta al aprobarlo
    expect(pos.stockDescontado, isTrue);

    final c = s.compraPorId(4)!;
    expect(c.estado, 'Recibida'); // Registrada (web) → Recibida
    expect(c.detalle.single.ivaPct, closeTo(.19, 1e-9));
    expect(c.total, closeTo(8 * 1100 * 1.19, 1e-6));
  });

  test('las compras y ventas nuevas son borradores hasta guardarlas', () {
    final s = AppStore();
    s.aplicarEstado(jsonDecode(jsonEncode(estadoDePrueba())));
    final c = s.crearCompra(s.proveedores.single, DateTime(2026, 12, 3));
    expect(c.esBorrador, isTrue);
    expect(s.compras.first, same(c));
    final v = s.crearVenta(
        cliente: s.clientes.single,
        fechaPedido: DateTime.now(),
        fechaVenta: DateTime.now(),
        departamento: 'Antioquia',
        municipio: 'Medellín',
        direccion: 'Calle 1',
        metodo: 'Nequi',
        ivaPct: 0);
    expect(s.agregarLineaVenta(v, s.productos.single, 4),
        'Solo hay 3 unidades de Mouse inalámbrico.');
    expect(s.agregarLineaVenta(v, s.productos.single, 2), isNull);
    expect(v.total, 118000);
    // Los borradores no cuentan en los indicadores.
    expect(s.pedidosActivos, 1);
  });

  test('el comprobante para la impresora es ESC/POS sin tildes', () {
    final s = AppStore();
    s.aplicarEstado(jsonDecode(jsonEncode(estadoDePrueba())));
    final bytes = ticketVenta(s.ventaPorId(10)!);
    expect(bytes.take(2), [0x1B, 0x40]);
    expect(bytes.every((b) => b < 256), isTrue);
    final texto = latin1.decode(bytes);
    expect(texto, contains('Venta #10'));
    expect(texto, contains('Mouse inalambrico'));
    expect(texto, contains('Laura Gomez'));
  });

  test('reconoce el formato real de la foto del producto', () {
    expect(formatoImagen([0xFF, 0xD8, 0xFF, 0xE0])?.$2, 'jpg');
    expect(formatoImagen([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])?.$2, 'png');
    expect(formatoImagen([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits])?.$2, 'webp');
    expect(formatoImagen('GIF89a'.codeUnits)?.$2, 'gif');
    expect(formatoImagen('no es imagen'.codeUnits), isNull);
    // Una foto sin extensión en el nombre se envía con su tipo real.
    expect(ArchivoLocal('foto', Uint8List.fromList([0xFF, 0xD8, 0xFF])).mime, 'image/jpeg');
  });
}
