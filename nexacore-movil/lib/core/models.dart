import 'dart:typed_data';

class Categoria {
  final int id;
  final String nombre;
  const Categoria(this.id, this.nombre);
}

class Movimiento {
  final DateTime fecha;
  final String tipo; // Entrada | Salida | Ajuste
  /// Entrada y Salida en positivo; Ajuste con signo (faltante negativo).
  final int cantidad;
  final String detalle;
  const Movimiento(this.fecha, this.tipo, this.cantidad, this.detalle);
}

/// Archivo elegido en el dispositivo (comprobante de pago o foto).
class ArchivoLocal {
  final String nombre;
  final Uint8List bytes;
  const ArchivoLocal(this.nombre, this.bytes);

  String get extension => nombre.split('.').last.toLowerCase();
  bool get esPdf => extension == 'pdf';

  /// Formato real según el contenido (el nombre del archivo puede no traer extensión).
  String get mime =>
      formatoImagen(bytes)?.$1 ??
      switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
}

/// Reconoce JPG, PNG, WEBP y GIF por sus primeros bytes: devuelve (tipo MIME, extensión).
(String, String)? formatoImagen(List<int> b) {
  bool empieza(List<int> firma, [int desde = 0]) =>
      b.length >= desde + firma.length &&
      List.generate(firma.length, (i) => b[desde + i] == firma[i]).every((x) => x);
  if (empieza([0xFF, 0xD8, 0xFF])) return ('image/jpeg', 'jpg');
  if (empieza([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return ('image/png', 'png');
  }
  if (empieza('RIFF'.codeUnits) && empieza('WEBP'.codeUnits, 8)) {
    return ('image/webp', 'webp');
  }
  if (empieza('GIF8'.codeUnits)) return ('image/gif', 'gif');
  return null;
}

class Producto {
  final int id;
  int idCategoria;
  String codigoBarras;
  String nombre;
  String descripcion;
  int stockMin;
  int stockMax;
  int existencias;
  double precioCompra;
  double precioVenta;
  bool activo;
  bool tieneFoto;
  String? fotoPath;
  String? fotoAsset;
  Uint8List? fotoBytes;

  /// Ruta de la foto en el servidor (/uploads/... o /Products/...).
  String? fotoUrl;
  final List<Movimiento> movimientos = [];

  Producto({
    required this.id,
    required this.idCategoria,
    required this.codigoBarras,
    required this.nombre,
    this.descripcion = '',
    required this.stockMin,
    required this.stockMax,
    required this.existencias,
    required this.precioCompra,
    required this.precioVenta,
    this.activo = true,
    this.tieneFoto = false,
    this.fotoPath,
    this.fotoAsset,
    this.fotoBytes,
    this.fotoUrl,
  });

  String get estado => activo ? 'Activo' : 'Inactivo';
  bool get stockBajo => existencias <= stockMin;
}

class Proveedor {
  final int id;
  final String nombre;
  final String nit;
  const Proveedor(this.id, this.nombre, this.nit);
}

class Cliente {
  final int id;
  String nombre;
  String documento;
  String telefono;
  String canal;
  String correo;
  String departamento;
  String municipio;
  String direccion;
  bool activo;
  Cliente(this.id, this.nombre, this.documento, this.telefono, this.canal,
      {this.correo = '',
      this.departamento = '',
      this.municipio = '',
      this.direccion = '',
      this.activo = true});
}

/// Línea del detalle de una compra o de una venta.
class Linea {
  final Producto producto;
  int cantidad;
  double precioUnitario;
  double ivaPct; // 0.19 = 19 %
  Linea(this.producto, this.cantidad, this.precioUnitario, this.ivaPct);

  double get subtotal => cantidad * precioUnitario;
  double get iva => subtotal * ivaPct;
  double get total => subtotal + iva;
}

double sumSubtotal(List<Linea> l) => l.fold(0.0, (a, b) => a + b.subtotal);
double sumIva(List<Linea> l) => l.fold(0.0, (a, b) => a + b.iva);
double sumTotal(List<Linea> l) => l.fold(0.0, (a, b) => a + b.total);

class Compra {
  final int id;
  Proveedor proveedor;
  DateTime fecha;
  final List<Linea> detalle = [];

  /// Borrador (aún no guardada) | Pendiente | En tránsito | Recibida | Anulada
  /// Las compras registradas desde la web entran recibidas de una vez (se muestran como Recibida).
  String estado;
  String? motivoAnulacion;
  String? novedad;
  DateTime? fechaRecepcion;
  final List<HistorialEstado> historial = [];
  Compra(this.id, this.proveedor, this.fecha, {this.estado = 'Borrador'});

  bool get esBorrador => id < 0;
  double get total => sumTotal(detalle);
  bool get editable => estado == 'Borrador' || estado == 'Pendiente';
  /// Igual que en la web: anular una compra Recibida resta del stock lo que ingresó.
  bool get anulable => estado != 'Anulada';
  bool get recepcionable => estado == 'Pendiente' || estado == 'En tránsito';
}

/// Cambio de estado registrado en el servidor (fecha, responsable y motivo).
class HistorialEstado {
  final String estado;
  final DateTime fecha;
  final String responsable;
  final String? detalle;
  const HistorialEstado(this.estado, this.fecha, this.responsable, this.detalle);
}

class Venta {
  final int id;
  Cliente cliente;
  DateTime fechaPedido;
  DateTime fechaVenta;

  /// 'Tienda virtual' | 'App móvil' | 'Panel web'
  String origen;
  String departamento;
  String municipio;
  String direccion;
  String metodoPago;
  double ivaPct;
  final List<Linea> detalle = [];

  /// Pendiente | Aprobada | En proceso | Finalizada | Cancelada (mismo flujo para la web y el POS)
  String estado;
  String? comprobante; // nombre del archivo adjunto en el servidor
  ArchivoLocal? comprobanteLocal; // elegido en una venta aún no registrada
  String? responsable;
  final List<HistorialEstado> historial = [];
  String? motivoAnulacion;
  String? aprobadoPor;
  DateTime? fechaAprobacion;
  String? motivoRechazo;
  DateTime? fechaRechazo;
  bool cobrada; // el stock ya fue descontado
  int intentosPago = 0;

  Venta({
    required this.id,
    required this.cliente,
    required this.fechaPedido,
    required this.fechaVenta,
    required this.origen,
    required this.departamento,
    required this.municipio,
    required this.direccion,
    required this.metodoPago,
    required this.ivaPct,
    this.estado = 'Pendiente',
    this.comprobante,
    this.cobrada = false,
  });

  double get subtotal => sumSubtotal(detalle);
  double get iva => sumIva(detalle);
  double get total => sumTotal(detalle);

  /// Venta del punto de venta que aún no se ha cobrado (no existe en el servidor).
  bool get esBorrador => id < 0;
  bool get editable => esBorrador;
  bool get esVentaWeb => origen == 'Tienda virtual';
  bool get tieneComprobante => comprobante != null || comprobanteLocal != null;
  bool get pendienteAprobacion => esVentaWeb && estado == 'Pendiente';

  /// Los pedidos de la tienda virtual descuentan el stock cuando el administrador los aprueba.
  bool stockDescontado = true;
}

class AdminUser {
  final int id;
  String nombres;
  String apellidos;
  String correo;
  String telefono;
  final String rol; // Administrador | Vendedor
  AdminUser(this.id, this.nombres, this.apellidos, this.correo, this.telefono,
      this.rol);

  String get nombre => '$nombres $apellidos'.trim();
}

const flujoVenta = ['Pendiente', 'Aprobada', 'En proceso', 'Finalizada'];

const departamentos = <String, List<String>>{
  'Antioquia': [
    'Medellín',
    'Bello',
    'Envigado',
    'Itagüí',
    'Rionegro',
    'Sabaneta'
  ],
  'Cundinamarca': ['Bogotá D.C.', 'Soacha', 'Chía', 'Zipaquirá', 'Facatativá'],
  'Valle del Cauca': ['Cali', 'Palmira', 'Buenaventura', 'Tuluá'],
  'Atlántico': ['Barranquilla', 'Soledad', 'Malambo'],
  'Santander': ['Bucaramanga', 'Floridablanca', 'Girón', 'Piedecuesta'],
  'Bolívar': ['Cartagena', 'Magangué', 'Turbaco'],
};

const metodosPago = ['Efectivo', 'PSE', 'Tarjeta de crédito', 'Nequi'];
const origenesVenta = ['Tienda virtual', 'App móvil', 'Panel web'];
