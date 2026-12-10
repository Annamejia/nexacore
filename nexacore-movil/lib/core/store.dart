import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart' show money;

/// Estado de la aplicación conectado a la API de NexaCore (la misma de la web).
/// Tras iniciar sesión se cargan las tablas con GET /api/estado; cada cambio
/// llama al endpoint REST correspondiente y luego vuelve a cargar los datos.
/// Las ventas del punto de venta y las compras se arman como borrador en el
/// teléfono y se registran en el servidor al cobrar / formalizar.
class AppStore extends ChangeNotifier {
  final api = Api();

  AppStore() {
    api.onUnauthorized = () {
      if (sesion != null) {
        logout();
        onSesionVencida?.call();
      }
    };
  }

  /// La UI muestra un aviso y vuelve al login cuando el token vence.
  void Function()? onSesionVencida;

  /// Avisos de pedidos nuevos de la tienda virtual (CA_M34_04).
  final nuevosPedidosWeb = StreamController<List<Venta>>.broadcast();

  bool cargando = false;
  String? errorCarga;
  DateTime? ultimaCarga;
  double ivaServidor = 0;

  // ───────────── Sesión ─────────────
  AdminUser? sesion;

  /// Devuelve el mensaje de error o null si el ingreso fue exitoso.
  Future<String?> login(String correo, String pass) async {
    if (correo.trim().isEmpty || pass.isEmpty) {
      return 'Ingresa tu usuario y tu clave.';
    }
    try {
      final r = await api.post(
          '/auth/login', {'email': correo.trim(), 'password': pass});
      final s = r['session'] as Map;
      if (s['kind'] != 'staff' || s['rol'] != 'Administrador') {
        return 'La aplicación móvil es de uso exclusivo del administrador.';
      }
      api.token = r['token'] as String;
      sesion = _usuarioDeSesion(s);
      await _cargarAlertasAtendidas();
      await recargar();
      _iniciarSondeo();
      return null;
    } on ApiError catch (e) {
      return e.message;
    }
  }

  AdminUser _usuarioDeSesion(Map s) => AdminUser(
        s['id'] as int,
        _une([s['primer_nombre'], s['segundo_nombre']]),
        _une([s['primer_apellido'], s['segundo_apellido']]),
        (s['email'] ?? '') as String,
        (s['telefono'] ?? '') as String,
        (s['rol'] ?? '') as String,
      );

  void logout() {
    _sondeo?.cancel();
    _sondeo = null;
    api.token = null;
    sesion = null;
    _limpiar();
    notifyListeners();
  }

  // Recuperar contraseña: el servidor envía un código de 6 dígitos al correo.
  /// Devuelve 'correo' si salió por correo o 'consola' si el servidor no tiene SMTP.
  Future<String> enviarCodigo(String correo) async {
    final r = await api.post('/auth/recuperar', {'email': correo.trim()});
    return (r['via'] ?? 'correo').toString();
  }

  Future<void> validarCodigo(String correo, String codigo) => api.post(
      '/auth/recuperar/validar', {'email': correo.trim(), 'codigo': codigo});

  Future<void> actualizarPassword(
          String correo, String codigo, String nueva, String confirmacion) =>
      api.post('/auth/recuperar/cambiar', {
        'email': correo.trim(),
        'codigo': codigo,
        'password': nueva,
        'confirm_password': confirmacion,
      });

  Future<void> guardarPerfil(
      String nombres, String apellidos, String correo, String tel) async {
    final n = _parte(nombres), a = _parte(apellidos);
    final r = await api.put('/auth/perfil', {
      'primer_nombre': n.$1,
      'segundo_nombre': n.$2,
      'primer_apellido': a.$1,
      'segundo_apellido': a.$2,
      'correo': correo.trim(),
      'telefono': tel.trim(),
    });
    sesion = _usuarioDeSesion(r['session'] as Map);
    notifyListeners();
  }

  /// "Ana María" → ('Ana', 'María').
  static (String, String) _parte(String v) {
    final p = v.trim().split(RegExp(r'\s+'));
    return (p.first, p.skip(1).join(' '));
  }

  // ───────────── Datos cargados del servidor ─────────────
  List<Categoria> categorias = [];
  List<Proveedor> proveedores = []; // activos (para nuevas compras)
  final Map<int, Proveedor> _proveedoresTodos = {};
  List<Cliente> clientes = []; // activos
  final Map<int, Cliente> _clientesTodos = {};
  List<Producto> productos = [];
  List<Compra> compras = [];
  List<Venta> ventas = [];
  final Map<int, String> _usuarios = {};

  // Borradores que aún no existen en el servidor (id negativo).
  final List<Compra> _borradoresCompra = [];
  final List<Venta> _borradoresVenta = [];
  int _sigBorrador = -1;

  final Set<int> _pedidosVistos = {};
  bool _primeraCarga = true;

  void _limpiar() {
    categorias = [];
    proveedores = [];
    _proveedoresTodos.clear();
    clientes = [];
    _clientesTodos.clear();
    productos = [];
    compras = [];
    ventas = [];
    _usuarios.clear();
    _borradoresCompra.clear();
    _borradoresVenta.clear();
    _pedidosVistos.clear();
    _primeraCarga = true;
    _firma = null;
    errorCarga = null;
  }

  Timer? _sondeo;

  /// Consulta el servidor cada 5 s (RNF-016) para reflejar pedidos y cambios
  /// de estado hechos desde la tienda virtual o el panel web.
  bool sondeoActivo = true;
  void _iniciarSondeo() {
    _sondeo?.cancel();
    _sondeo = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!sondeoActivo) return;
      if (sesion == null || cargando) return;
      try {
        await recargar(silencioso: true);
      } catch (_) {}
    });
  }

  Future<void> refrescar() => recargar();

  int? _firma;

  /// Vuelve a leer todas las tablas desde GET /api/estado.
  Future<void> recargar({bool silencioso = false}) async {
    if (sesion == null) return;
    cargando = true;
    if (!silencioso) notifyListeners();
    try {
      final e = await api.get('/estado') as Map<String, dynamic>;
      final firma = jsonEncode(e).hashCode;
      if (silencioso && firma == _firma) {
        cargando = false;
        return; // sin cambios: no se redibuja la pantalla
      }
      _firma = firma;
      aplicarEstado(e);
      errorCarga = null;
      ultimaCarga = DateTime.now();
    } on ApiError catch (err) {
      errorCarga = err.message;
      if (!silencioso) rethrow;
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  static List<Map<String, dynamic>> _tabla(Map<String, dynamic> e, String k) =>
      ((e[k] as List?) ?? const []).cast<Map<String, dynamic>>();

  static double _n(Object? v) =>
      v == null ? 0 : (v is num ? v.toDouble() : double.tryParse('$v') ?? 0);
  static int _i(Object? v) =>
      v == null ? 0 : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
  static DateTime _f(Object? v) =>
      v == null ? DateTime.now() : DateTime.parse('$v').toLocal();
  static String _une(List<Object?> partes) => partes
      .where((p) => p != null && '$p'.trim().isNotEmpty)
      .map((p) => '$p'.trim())
      .join(' ');

  static String estadoPedido(int id) => switch (id) {
        1 => 'Pendiente',
        5 => 'Aprobada',
        2 => 'En proceso',
        3 => 'Finalizada',
        4 => 'Cancelada',
        _ => 'Pendiente',
      };

  static int idEstadoPedido(String estado) => switch (estado) {
        'Aprobada' => 5,
        'En proceso' => 2,
        'Finalizada' => 3,
        'Cancelada' => 4,
        _ => 1,
      };

  /// Convierte la respuesta de GET /api/estado en los modelos de la app.
  @visibleForTesting
  void aplicarEstado(Map<String, dynamic> e) {
    ivaServidor = _n(e['iva']);
    _usuarios
      ..clear()
      ..addEntries(_tabla(e, 'usuario').map((u) => MapEntry(
          _i(u['id_usuario']),
          _une([u['primer_nombre'], u['primer_apellido']]))));

    categorias = _tabla(e, 'categoria')
        .map((c) => Categoria(_i(c['id_categoria']), '${c['nombre']}'))
        .toList();

    _proveedoresTodos
      ..clear()
      ..addEntries(_tabla(e, 'proveedor').map((p) => MapEntry(
          _i(p['id_proveedor']),
          Proveedor(_i(p['id_proveedor']), '${p['razon_social'] ?? ''}',
              '${p['numero_documento'] ?? ''}'))));
    proveedores = _tabla(e, 'proveedor')
        .where((p) => p['estado'] == 'Activo')
        .map((p) => _proveedoresTodos[_i(p['id_proveedor'])]!)
        .toList();

    _clientesTodos
      ..clear()
      ..addEntries(_tabla(e, 'cliente').map((c) => MapEntry(
          _i(c['id_cliente']),
          Cliente(
            _i(c['id_cliente']),
            _une([
              c['primer_nombre'],
              c['segundo_nombre'],
              c['primer_apellido'],
              c['segundo_apellido']
            ]),
            '${c['documento'] ?? ''}',
            '${c['telefono'] ?? ''}',
            '${c['canal_contacto'] ?? ''}',
            correo: '${c['correo'] ?? ''}',
            departamento: '${c['departamento'] ?? ''}',
            municipio: '${c['municipio'] ?? ''}',
            direccion: '${c['direccion'] ?? ''}',
            activo: c['estado'] == 'Activo',
          ))));
    clientes = _clientesTodos.values.where((c) => c.activo).toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));

    // Productos, fotos y kardex
    final fotos = <int, String>{};
    for (final f in _tabla(e, 'galeria_fotos')) {
      fotos.putIfAbsent(_i(f['id_producto']), () => '${f['url_imagen']}');
    }
    final prods = <int, Producto>{};
    for (final p in _tabla(e, 'producto')) {
      final id = _i(p['id_producto']);
      prods[id] = Producto(
        id: id,
        idCategoria: _i(p['id_categoria']),
        codigoBarras: '${p['codigo_barra'] ?? ''}',
        nombre: '${p['nombre'] ?? ''}',
        descripcion: '${p['descripcion'] ?? ''}',
        stockMin: _i(p['stock_min']),
        stockMax: _i(p['stock_max']),
        existencias: _i(p['existencia_actual']),
        precioCompra: _n(p['precio_compra']),
        precioVenta: _n(p['precio_venta']),
        activo: p['estado'] == 'Activo',
        tieneFoto: fotos.containsKey(id),
        fotoUrl: fotos[id],
      );
    }
    for (final m in _tabla(e, 'movimiento_inventario')) {
      final p = prods[_i(m['id_producto'])];
      if (p == null) continue;
      final tipo = '${m['tipo']}';
      final cant = _i(m['cantidad']);
      p.movimientos.add(Movimiento(_f(m['fecha']), tipo,
          tipo == 'Ajuste' ? cant : cant.abs(), '${m['detalle'] ?? ''}'));
    }
    productos = prods.values.toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));

    Producto prod(int id) =>
        prods[id] ??
        Producto(
            id: id,
            idCategoria: 0,
            codigoBarras: '',
            nombre: 'Producto #$id',
            stockMin: 0,
            stockMax: 0,
            existencias: 0,
            precioCompra: 0,
            precioVenta: 0,
            activo: false);

    double pct(Object? iva, int cant, double precio) {
      final base = cant * precio;
      return base == 0 ? 0 : _n(iva) / base;
    }

    // Historial de estados
    final hist = <String, List<HistorialEstado>>{};
    for (final h in _tabla(e, 'historial_estado')) {
      hist.putIfAbsent('${h['entidad']}#${h['id_registro']}', () => []).add(
          HistorialEstado(
              '${h['estado']}' == 'Entregado'
                  ? 'Finalizada'
                  : '${h['estado']}' == 'Cancelado'
                      ? 'Cancelada'
                      : '${h['estado']}',
              _f(h['fecha']),
              _usuarios[_i(h['id_usuario'])] ??
                  (h['id_usuario'] == null ? 'Cliente / sistema' : 'Usuario'),
              h['detalle'] as String?));
    }

    // Compras
    final lineasCompra = <int, List<Map<String, dynamic>>>{};
    for (final l in _tabla(e, 'compra_producto')) {
      lineasCompra.putIfAbsent(_i(l['id_compra']), () => []).add(l);
    }
    final servidorCompras = _tabla(e, 'compra').map((c) {
      final id = _i(c['id_compra']);
      final estado = '${c['estado']}' == 'Registrada' ? 'Recibida' : '${c['estado']}';
      final compra = Compra(
          id,
          _proveedoresTodos[_i(c['id_proveedor'])] ??
              Proveedor(_i(c['id_proveedor']), 'Proveedor', ''),
          _f(c['fecha_compra']),
          estado: estado)
        ..motivoAnulacion = c['motivo_anulacion'] as String?
        ..novedad = c['novedad'] as String?
        ..fechaRecepcion =
            c['fecha_recepcion'] == null ? null : _f(c['fecha_recepcion']);
      for (final l in lineasCompra[id] ?? const <Map<String, dynamic>>[]) {
        final cant = _i(l['cantidad']);
        final precio = _n(l['precio_unitario']);
        compra.detalle.add(Linea(prod(_i(l['id_producto'])), cant, precio,
            pct(l['iva_producto'], cant, precio)));
      }
      compra.historial.addAll(hist['compra#$id'] ?? const []);
      return compra;
    }).toList();

    // Ventas (pedidos)
    final lineasPedido = <int, List<Map<String, dynamic>>>{};
    for (final l in _tabla(e, 'detalle_pedido')) {
      lineasPedido.putIfAbsent(_i(l['id_pedido']), () => []).add(l);
    }
    final servidorVentas = _tabla(e, 'pedido').map((p) {
      final id = _i(p['id_pedido']);
      final estado = estadoPedido(_i(p['id_estado_pedido']));
      final cli = _clientesTodos[_i(p['id_cliente'])] ??
          Cliente(_i(p['id_cliente']), 'Cliente', '', '', '');
      final lineas = lineasPedido[id] ?? const <Map<String, dynamic>>[];
      final ivaLinea = lineas.isEmpty
          ? ivaServidor
          : pct(lineas.first['iva_producto'], _i(lineas.first['cantidad']),
              _n(lineas.first['precio_unitario']));
      final v = Venta(
        id: id,
        cliente: cli,
        fechaPedido: _f(p['fecha_pedido']),
        fechaVenta: _f(p['fecha_pedido']),
        origen: '${p['origen'] ?? 'Tienda virtual'}',
        departamento: '${p['departamento'] ?? cli.departamento}',
        municipio: '${p['municipio'] ?? cli.municipio}',
        direccion: '${p['direccion_envio'] ?? ''}',
        metodoPago: '${p['metodo_pago'] ?? ''}',
        ivaPct: ivaLinea,
        estado: estado,
        comprobante: p['comprobante_pago'] as String?,
        cobrada: estado != 'Cancelada',
      )
        ..responsable = _usuarios[_i(p['id_usuario'])]
        ..motivoAnulacion = p['motivo_anulacion'] as String?
        ..stockDescontado = p['stock_descontado'] != false;
      for (final l in lineas) {
        final cant = _i(l['cantidad']);
        final precio = _n(l['precio_unitario']);
        v.detalle.add(Linea(prod(_i(l['id_producto'])), cant, precio,
            pct(l['iva_producto'], cant, precio)));
      }
      v.historial.addAll(hist['pedido#$id'] ?? const []);
      final aprob = v.historial.where((h) => h.estado == 'Aprobada').lastOrNull;
      if (aprob != null) {
        v.aprobadoPor = aprob.responsable;
        v.fechaAprobacion = aprob.fecha;
      }
      return v;
    }).toList();

    // Los borradores siguen apuntando a los productos recién cargados.
    for (final b in [..._borradoresVenta, ..._borradoresCompra]) {
      final List<Linea> det = b is Venta ? b.detalle : (b as Compra).detalle;
      final nuevas = det
          .map((l) => Linea(prod(l.producto.id), l.cantidad, l.precioUnitario,
              l.ivaPct))
          .toList();
      det
        ..clear()
        ..addAll(nuevas);
    }

    // Aviso de pedidos nuevos de la tienda virtual
    final nuevos = servidorVentas
        .where((v) =>
            v.esVentaWeb &&
            v.estado == 'Pendiente' &&
            !_pedidosVistos.contains(v.id))
        .toList();
    _pedidosVistos.addAll(servidorVentas.map((v) => v.id));
    if (!_primeraCarga && nuevos.isNotEmpty) nuevosPedidosWeb.add(nuevos);
    _primeraCarga = false;

    servidorCompras.sort((a, b) => b.id.compareTo(a.id));
    servidorVentas.sort((a, b) => b.id.compareTo(a.id));
    compras = [..._borradoresCompra, ...servidorCompras];
    ventas = [..._borradoresVenta, ...servidorVentas];
    for (final p in productos) {
      _revisarAlerta(p);
    }
  }

  void _publicarBorradores() {
    compras = [
      ..._borradoresCompra,
      ...compras.where((c) => !c.esBorrador),
    ];
    ventas = [
      ..._borradoresVenta,
      ...ventas.where((v) => !v.esBorrador),
    ];
    notifyListeners();
  }

  Compra? compraPorId(int id) => compras.where((c) => c.id == id).firstOrNull;
  Venta? ventaPorId(int id) => ventas.where((v) => v.id == id).firstOrNull;
  Producto? productoPorId(int id) =>
      productos.where((p) => p.id == id).firstOrNull;

  String categoriaNombre(int id) =>
      categorias.where((c) => c.id == id).firstOrNull?.nombre ?? 'Sin categoría';

  Future<String?> agregarCategoria(String nombre) async {
    final limpia = nombre.trim();
    if (limpia.isEmpty) return 'El nombre de la categoría es obligatorio.';
    if (categorias.any((c) => c.nombre.toLowerCase() == limpia.toLowerCase())) {
      return 'Ya existe una categoría con ese nombre.';
    }
    try {
      await api.post('/categorias', {'nombre': limpia});
      await recargar();
      return null;
    } on ApiError catch (e) {
      return e.message;
    }
  }

  // ───────────── Productos ─────────────
  bool codigoExiste(String code, {int? exceptoId}) =>
      productos.any((p) => p.codigoBarras == code.trim() && p.id != exceptoId);

  Producto? porCodigo(String code) =>
      productos.where((p) => p.codigoBarras == code.trim()).firstOrNull;

  Map<String, Object?> _datosProducto(int idCategoria, String codigo,
          String nombre, String descripcion, int min, int max, double pc,
          double pv, bool activo) =>
      {
        'id_categoria': idCategoria,
        'codigo_barra': codigo.trim(),
        'nombre': nombre.trim(),
        'descripcion': descripcion.trim(),
        'stock_min': min,
        'stock_max': max,
        'precio_compra': pc,
        'precio_venta': pv,
        'estado': activo ? 'Activo' : 'Inactivo',
      };

  Future<void> agregarProducto({
    required int idCategoria,
    required String codigo,
    required String nombre,
    required String descripcion,
    required int min,
    required int max,
    required int existencias,
    required double pc,
    required double pv,
    ArchivoLocal? foto,
  }) async {
    final r = await api.post('/productos', {
      ..._datosProducto(
          idCategoria, codigo, nombre, descripcion, min, max, pc, pv, true),
      'existencia_inicial': existencias,
    });
    if (foto != null) {
      await api.upload('/productos/${r['id_producto']}/fotos', 'foto', foto);
    }
    await recargar();
  }

  Future<void> editarProducto(
    Producto p, {
    required int idCategoria,
    required String codigo,
    required String nombre,
    required String descripcion,
    required int min,
    required int max,
    required int existencias,
    required double pc,
    required double pv,
    ArchivoLocal? foto,
  }) async {
    await api.put(
        '/productos/${p.id}',
        _datosProducto(idCategoria, codigo, nombre, descripcion, min, max, pc,
            pv, p.activo));
    // Las existencias solo cambian con un movimiento de ajuste (queda en el kardex).
    if (existencias != p.existencias) {
      await api.post('/productos/inventario-ciego', {
        'items': [
          {'id_producto': p.id, 'contado': existencias}
        ]
      });
    }
    if (foto != null) {
      await api.upload('/productos/${p.id}/fotos', 'foto', foto);
    }
    await recargar();
  }

  Future<void> cambiarEstadoProducto(Producto p) async {
    await api.patch('/productos/${p.id}/estado',
        {'estado': p.activo ? 'Inactivo' : 'Activo'});
    await recargar();
  }

  // ───────────── Compras ─────────────
  /// Nueva compra: queda como borrador en el teléfono hasta formalizarla.
  Compra crearCompra(Proveedor prov, DateTime fecha) {
    final c = Compra(_sigBorrador--, prov, fecha);
    _borradoresCompra.insert(0, c);
    _publicarBorradores();
    return c;
  }

  Map<String, Object?> _cuerpoCompra(Compra c, {bool pendiente = false}) => {
        if (pendiente) 'pendiente': true,
        'id_proveedor': c.proveedor.id,
        'fecha_compra':
            '${c.fecha.year.toString().padLeft(4, '0')}-${c.fecha.month.toString().padLeft(2, '0')}-${c.fecha.day.toString().padLeft(2, '0')}',
        'items': c.detalle
            .map((l) => {
                  'id_producto': l.producto.id,
                  'cantidad': l.cantidad,
                  'precio_unitario': l.precioUnitario,
                  'iva_pct': l.ivaPct,
                })
            .toList(),
      };

  /// En una compra Pendiente (ya registrada) los cambios se guardan en el servidor.
  Future<void> _guardarCompra(Compra c) async {
    if (c.esBorrador) {
      _publicarBorradores();
      return;
    }
    if (c.detalle.isEmpty) {
      throw const ApiError(
          400, 'La compra debe tener al menos un producto. Si no la necesitas, anúlala.');
    }
    try {
      await api.put('/compras/${c.id}', _cuerpoCompra(c));
    } finally {
      await recargar();
    }
  }

  Future<void> editarEncabezadoCompra(
      Compra c, Proveedor prov, DateTime fecha) {
    c.proveedor = prov;
    c.fecha = fecha;
    return _guardarCompra(c);
  }

  Future<void> agregarLineaCompra(
      Compra c, Producto p, int cant, double precio, double ivaPct) {
    final ex = c.detalle.where((l) => l.producto.id == p.id).firstOrNull;
    if (ex != null) {
      ex.cantidad += cant;
      ex.precioUnitario = precio;
      ex.ivaPct = ivaPct;
    } else {
      c.detalle.add(Linea(p, cant, precio, ivaPct));
    }
    return _guardarCompra(c);
  }

  Future<void> quitarLineaCompra(Compra c, Linea l) {
    c.detalle.remove(l);
    return _guardarCompra(c);
  }

  /// Registra el borrador en el servidor como compra Pendiente. Devuelve la compra guardada.
  Future<Compra> formalizarCompra(Compra c) async {
    final r = await api.post('/compras', _cuerpoCompra(c, pendiente: true));
    _borradoresCompra.remove(c);
    await recargar();
    final id = _i(r['id_compra']);
    return compraPorId(id) ?? c;
  }

  Future<void> marcarEnTransito(Compra c) async {
    await api.patch('/compras/${c.id}/estado', {'estado': 'En tránsito'});
    await recargar();
  }

  Future<void> anularCompra(Compra c, String motivo) async {
    if (c.esBorrador) {
      _borradoresCompra.remove(c);
      _publicarBorradores();
      return;
    }
    await api.post('/compras/${c.id}/anular', {'motivo': motivo});
    await recargar();
  }

  /// Confirma la recepción: el servidor carga lo recibido al stock (HU_M23).
  Future<void> recepcionar(
      Compra c, Map<int, int> recibidas, String? novedad) async {
    await api.post('/compras/${c.id}/recepcion', {
      'items': recibidas.entries
          .map((e) => {'id_producto': e.key, 'cantidad_recibida': e.value})
          .toList(),
      if (novedad != null && novedad.isNotEmpty) 'novedad': novedad,
    });
    await recargar();
  }

  // ───────────── Ventas ─────────────
  /// Nueva venta del punto de venta: borrador hasta que se cobra.
  Venta crearVenta({
    required Cliente cliente,
    required DateTime fechaPedido,
    required DateTime fechaVenta,
    required String departamento,
    required String municipio,
    required String direccion,
    required String metodo,
    required double ivaPct,
    ArchivoLocal? comprobante,
  }) {
    final v = Venta(
      id: _sigBorrador--,
      cliente: cliente,
      fechaPedido: fechaPedido,
      fechaVenta: fechaVenta,
      origen: 'App móvil',
      departamento: departamento,
      municipio: municipio,
      direccion: direccion,
      metodoPago: metodo,
      ivaPct: ivaServidor,
      estado: 'Borrador',
    )..comprobanteLocal = comprobante;
    _borradoresVenta.insert(0, v);
    _publicarBorradores();
    return v;
  }

  /// Registro rápido de cliente desde el punto de venta.
  Future<Cliente> agregarCliente({
    required String nombre,
    required String apellido,
    required String documento,
    required String telefono,
    required String canal,
    String correo = '',
  }) async {
    final r = await api.post('/clientes/rapido', {
      'primer_nombre': nombre.trim(),
      'primer_apellido': apellido.trim(),
      'documento': documento.trim(),
      'telefono': telefono.trim(),
      'canal_contacto': canal,
      if (correo.trim().isNotEmpty) 'correo': correo.trim(),
    });
    await recargar();
    return _clientesTodos[_i(r['id_cliente'])]!;
  }

  bool documentoExiste(String doc) =>
      _clientesTodos.values.any((c) => c.documento == doc.trim());

  /// Agrega (o suma) un producto al detalle. Devuelve un error o null.
  String? agregarLineaVenta(Venta v, Producto p, int cant) {
    if (!v.esBorrador) return 'La venta ya fue registrada.';
    if (!p.activo) return 'El producto está inactivo y no puede venderse.';
    final ya = v.detalle.where((l) => l.producto.id == p.id).firstOrNull;
    final enCarrito = ya?.cantidad ?? 0;
    if (p.existencias <= 0) return 'Sin existencias de ${p.nombre}.';
    if (enCarrito + cant > p.existencias) {
      return 'Solo hay ${p.existencias} unidades de ${p.nombre}.';
    }
    if (ya != null) {
      ya.cantidad += cant;
    } else {
      v.detalle.add(Linea(p, cant, p.precioVenta, v.ivaPct));
    }
    notifyListeners();
    return null;
  }

  void cambiarCantidadLinea(Venta v, Linea l, int nueva) {
    if (nueva <= 0) {
      v.detalle.remove(l);
    } else if (nueva <= l.producto.existencias) {
      l.cantidad = nueva;
    }
    notifyListeners();
  }

  /// Pasarela de pago simulada (PSE / Nequi / tarjeta): la tarjeta se rechaza
  /// en el primer intento para mostrar el flujo de rechazo.
  bool procesarPago(Venta v, String metodo) {
    v.intentosPago++;
    if (metodo == 'Tarjeta de crédito' && v.intentosPago == 1) return false;
    v.metodoPago = metodo;
    return true;
  }

  /// Registra la venta cobrada en el servidor (descuenta el stock) y sube el
  /// comprobante si se adjuntó. Devuelve la venta ya registrada.
  /// El segundo valor es un aviso si el comprobante no se pudo subir.
  Future<(Venta, String?)> confirmarCobro(Venta v) async {
    final r = await api.post('/pedidos', {
      'origen': 'App móvil',
      'id_cliente': v.cliente.id,
      'direccion_envio': v.direccion,
      'departamento': v.departamento,
      'municipio': v.municipio,
      'metodo_pago': v.metodoPago,
      'items': v.detalle
          .map((l) => {'id_producto': l.producto.id, 'cantidad': l.cantidad})
          .toList(),
    });
    final id = _i(r['id_pedido']);
    _borradoresVenta.remove(v);
    _pedidosVistos.add(id);
    String? aviso;
    if (v.comprobanteLocal != null) {
      try {
        await api.upload(
            '/pedidos/$id/comprobante', 'comprobante', v.comprobanteLocal!);
      } on ApiError catch (e) {
        aviso = e.message;
      }
    }
    try {
      await recargar();
    } catch (_) {}
    return (
      ventaPorId(id) ?? v,
      aviso == null
          ? null
          : 'La venta #$id quedó registrada, pero el comprobante no se pudo subir: $aviso. Adjúntalo desde el detalle.'
    );
  }

  Future<void> adjuntarComprobante(Venta v, ArchivoLocal archivo) async {
    if (v.esBorrador) {
      v.comprobanteLocal = archivo;
      notifyListeners();
      return;
    }
    await api.upload('/pedidos/${v.id}/comprobante', 'comprobante', archivo);
    await recargar();
  }

  /// Descarga el comprobante guardado en el servidor.
  Future<Uint8List> descargarComprobante(Venta v) async {
    if (v.comprobanteLocal != null) return v.comprobanteLocal!.bytes;
    return Uint8List.fromList(await api.bytes('/pedidos/${v.id}/comprobante'));
  }

  Future<void> cambiarEstadoVenta(Venta v, String nuevo, {String? motivo}) async {
    await api.patch('/pedidos/${v.id}/estado', {
      'id_estado_pedido': idEstadoPedido(nuevo),
      if (motivo != null) 'motivo': motivo,
    });
    await recargar();
  }

  /// Aprueba un pedido de la tienda virtual (pago verificado).
  Future<void> aprobarVentaWeb(Venta v) => cambiarEstadoVenta(v, 'Aprobada');

  /// Rechazo = cancelación con motivo: el servidor devuelve el stock.
  Future<void> rechazarVentaWeb(Venta v, String motivo) =>
      cambiarEstadoVenta(v, 'Cancelada', motivo: 'Rechazada: ${motivo.trim()}');

  /// Cancelar = anular: conserva el registro y el servidor devuelve el stock.
  Future<void> anularVenta(Venta v, String motivo) async {
    if (v.esBorrador) {
      _borradoresVenta.remove(v);
      _publicarBorradores();
      return;
    }
    await cambiarEstadoVenta(v, 'Cancelada', motivo: motivo);
  }

  // ───────────── Inventario ciego ─────────────
  /// Envía el conteo físico; el servidor ajusta y registra los movimientos.
  /// Devuelve cuántos productos tuvieron diferencia.
  Future<int> ajustarInventario(Map<int, int> contado) async {
    final r = await api.post('/productos/inventario-ciego', {
      'items': contado.entries
          .map((e) => {'id_producto': e.key, 'contado': e.value})
          .toList(),
    });
    await recargar();
    return ((r['ajustes'] as List?) ?? const []).length;
  }

  // Alertas atendidas: se recuerdan en el teléfono.
  Future<void> _cargarAlertasAtendidas() async {
    final prefs = await SharedPreferences.getInstance();
    alertasAtendidas
      ..clear()
      ..addAll((prefs.getStringList('alertas_atendidas') ?? const [])
          .map(int.parse));
  }

  Future<void> _guardarAlertasAtendidas() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('alertas_atendidas',
        alertasAtendidas.map((e) => '$e').toList());
  }

  Iterable<Venta> get _ventasReales => ventas.where((v) => !v.esBorrador);
  Iterable<Compra> get _comprasReales => compras.where((c) => !c.esBorrador);

  // ───────────── Dashboard / reportes ─────────────
  final Set<int> alertasAtendidas = {};

  void _revisarAlerta(Producto p) {
    if (!p.stockBajo) alertasAtendidas.remove(p.id);
  }

  List<Producto> get alertasStock => productos
      .where((p) => p.activo && p.stockBajo && !alertasAtendidas.contains(p.id))
      .toList();

  List<Producto> get productosStockBajo =>
      productos.where((p) => p.activo && p.stockBajo).toList();

  int get productosDisponibles =>
      productos.where((p) => p.activo && p.existencias > 0).length;

  int get pedidosRegistrados30Dias {
    final desde = DateTime.now().subtract(const Duration(days: 30));
    return _ventasReales.where((v) => !v.fechaPedido.isBefore(desde)).length;
  }

  int get pedidosActivos => _ventasReales
      .where((v) =>
          v.estado == 'Pendiente' ||
          v.estado == 'Aprobada' ||
          v.estado == 'En proceso')
      .length;

  void marcarAlertaAtendida(Producto p) {
    alertasAtendidas.add(p.id);
    _guardarAlertasAtendidas();
    notifyListeners();
  }

  Iterable<Venta> get _ventasValidas =>
      _ventasReales.where((v) => v.estado != 'Cancelada');

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  double get ventasHoy => _ventasValidas
      .where((v) => _mismoDia(v.fechaVenta, DateTime.now()))
      .fold(0.0, (a, v) => a + v.total);

  int get transaccionesHoy => _ventasValidas
      .where((v) => _mismoDia(v.fechaVenta, DateTime.now()))
      .length;

  int get pedidosPendientes =>
      _ventasReales.where((v) => v.estado == 'Pendiente').length;

  int get ventasWebPendientes => _ventasReales
      .where((v) => v.esVentaWeb && v.estado == 'Pendiente')
      .length;

  int get ventasPos => _ventasReales.where((v) => !v.esVentaWeb).length;

  int get ventasWeb => _ventasReales.where((v) => v.esVentaWeb).length;

  bool _esVentaKpi(Venta v) =>
      v.estado == 'En proceso' ||
      v.estado == 'Finalizada' ||
      v.estado == 'Entregado';
  double get ventasMes {
    final inicio = DateTime(DateTime.now().year, DateTime.now().month);
    return _ventasReales
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(inicio))
        .fold(0.0, (a, v) => a + v.subtotal);
  }

  double get ventasMesAnteriorComparable {
    final ahora = DateTime.now();
    final ini = DateTime(ahora.year, ahora.month - 1);
    final dias = DateTime(ini.year, ini.month + 1, 0).day;
    final fin = DateTime(
        ini.year, ini.month, (ahora.day < dias ? ahora.day : dias) + 1);
    return _ventasReales
        .where((v) =>
            _esVentaKpi(v) &&
            !v.fechaVenta.isBefore(ini) &&
            v.fechaVenta.isBefore(fin))
        .fold(0.0, (a, v) => a + v.subtotal);
  }

  double get variacionVentasMes {
    final anterior = ventasMesAnteriorComparable;
    return anterior == 0 ? 0 : (ventasMes - anterior) * 100 / anterior;
  }

  /// Ventas y compras por mes; las compras anuladas y ventas no válidas se excluyen.
  List<MapEntry<String, DashboardMetric>> ventasComprasSeisMeses() {
    const meses = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic'
    ];
    final ahora = DateTime.now();
    return List.generate(6, (i) {
      final fecha = DateTime(ahora.year, ahora.month - 5 + i);
      final ventasMes = _ventasValidas.where((v) =>
          _esVentaKpi(v) &&
          v.fechaVenta.year == fecha.year &&
          v.fechaVenta.month == fecha.month);
      final comprasMes = _comprasReales.where((c) =>
          c.estado != 'Anulada' &&
          c.fecha.year == fecha.year &&
          c.fecha.month == fecha.month);
      final ventaTotal =
          ventasMes.fold<double>(0, (total, v) => total + v.subtotal);
      final compraTotal = comprasMes.fold<double>(
          0, (total, c) => total + sumSubtotal(c.detalle));
      return MapEntry(
        meses[fecha.month - 1],
        DashboardMetric(
          cantidad: ventasMes.length,
          valor: ventaTotal,
          costo: compraTotal,
        ),
      );
    });
  }

  /// Ventas y compras por día de la semana actual, sin IVA.
  List<MapEntry<String, DashboardMetric>> ventasComprasSemana() {
    const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final hoy = DateTime.now();
    final inicioSemana = DateTime(hoy.year, hoy.month, hoy.day)
        .subtract(Duration(days: hoy.weekday - 1));
    return List.generate(7, (i) {
      final fecha = inicioSemana.add(Duration(days: i));
      final ventasDia = _ventasValidas
          .where((v) => _esVentaKpi(v) && _mismoDia(v.fechaVenta, fecha));
      final comprasDia = _comprasReales
          .where((c) => c.estado != 'Anulada' && _mismoDia(c.fecha, fecha));
      return MapEntry(
        '${dias[i]} ${fecha.day}',
        DashboardMetric(
          cantidad: ventasDia.length,
          valor: ventasDia.fold<double>(0, (total, v) => total + v.subtotal),
          costo: comprasDia.fold<double>(
              0, (total, c) => total + sumSubtotal(c.detalle)),
        ),
      );
    });
  }

  List<MapEntry<String, DashboardMetric>> get resumenPedidos30Dias {
    const estados = [
      ('Pendiente', 'Pendiente'),
      ('Aprobada', 'Aprobada'),
      ('En proceso', 'En proceso'),
      ('Finalizada', 'Entregado'),
      ('Cancelada', 'Cancelado'),
    ];
    final desde = DateTime.now().subtract(const Duration(days: 30));
    return estados.map((e) {
      final pedidos = _ventasReales
          .where((v) => v.estado == e.$1 && !v.fechaPedido.isBefore(desde));
      return MapEntry(
        e.$2,
        DashboardMetric(
          cantidad: pedidos.length,
          valor: pedidos.fold<double>(0, (total, v) => total + v.subtotal),
        ),
      );
    }).toList();
  }

  List<MapEntry<String, DashboardMetric>> get ventasPorMetodoPago30Dias {
    final desde = DateTime.now().subtract(const Duration(days: 30));
    final m = <String, DashboardMetric>{};
    for (final v in _ventasValidas
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))) {
      final anterior = m[v.metodoPago] ?? const DashboardMetric();
      m[v.metodoPago] = DashboardMetric(
        cantidad: anterior.cantidad + 1,
        valor: anterior.valor + v.subtotal,
      );
    }
    return {...metodosPago, ...m.keys}
        .map((metodo) => MapEntry(metodo, m[metodo] ?? const DashboardMetric()))
        .toList();
  }

  List<MapEntry<String, DashboardMetric>> get rentabilidadPorCategoria30Dias {
    final desde = DateTime.now().subtract(const Duration(days: 30));
    final m = <String, DashboardMetric>{};
    for (final v in _ventasValidas
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))) {
      for (final linea in v.detalle) {
        final nombre = categoriaNombre(linea.producto.idCategoria);
        final anterior = m[nombre] ?? const DashboardMetric();
        m[nombre] = DashboardMetric(
          cantidad: anterior.cantidad + linea.cantidad,
          valor: anterior.valor + linea.subtotal,
          costo: anterior.costo + linea.cantidad * linea.producto.precioCompra,
        );
      }
    }
    return m.entries.toList()
      ..sort((a, b) => b.value.valor.compareTo(a.value.valor));
  }

  List<MapEntry<String, DashboardMetric>> get ventasPorMunicipio90Dias {
    final desde = DateTime.now().subtract(const Duration(days: 90));
    final m = <String, DashboardMetric>{};
    for (final v in _ventasValidas
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))) {
      final anterior = m[v.municipio] ?? const DashboardMetric();
      m[v.municipio] = DashboardMetric(
        cantidad: anterior.cantidad + 1,
        valor: anterior.valor + v.subtotal,
      );
    }
    return m.entries.toList()
      ..sort((a, b) => b.value.valor.compareTo(a.value.valor));
  }

  List<MapEntry<String, DashboardMetric>> get comprasPorProveedor90Dias {
    final desde = DateTime.now().subtract(const Duration(days: 90));
    final m = <String, DashboardMetric>{};
    for (final c in _comprasReales
        .where((c) => c.estado != 'Anulada' && !c.fecha.isBefore(desde))) {
      final anterior = m[c.proveedor.nombre] ?? const DashboardMetric();
      m[c.proveedor.nombre] = DashboardMetric(
        cantidad: anterior.cantidad + 1,
        valor: anterior.valor + sumSubtotal(c.detalle),
      );
    }
    return m.entries.toList()
      ..sort((a, b) => b.value.valor.compareTo(a.value.valor));
  }

  List<MapEntry<String, DashboardMetric>> get productosPorCategoria90Dias {
    final desde = DateTime.now().subtract(const Duration(days: 90));
    final unidades = <int, int>{};
    for (final v in _ventasValidas
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))) {
      for (final linea in v.detalle) {
        unidades.update(
            linea.producto.idCategoria, (total) => total + linea.cantidad,
            ifAbsent: () => linea.cantidad);
      }
    }
    return categorias
        .map((c) => MapEntry(
              c.nombre,
              DashboardMetric(cantidad: unidades[c.id] ?? 0),
            ))
        .toList()
      ..sort((a, b) => b.value.cantidad.compareTo(a.value.cantidad));
  }

  /// Serie para el gráfico: 7 días o 6 semanas.
  List<MapEntry<String, double>> serieVentas({required bool porSemana}) {
    final hoy = DateTime.now();
    const dias = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    if (!porSemana) {
      return List.generate(7, (i) {
        final d = hoy.subtract(Duration(days: 6 - i));
        final t = _ventasValidas
            .where((v) => _mismoDia(v.fechaVenta, d))
            .fold(0.0, (a, v) => a + v.total);
        return MapEntry(dias[d.weekday - 1], t);
      });
    }
    return List.generate(6, (i) {
      final fin = hoy.subtract(Duration(days: 7 * (5 - i)));
      final ini = fin.subtract(const Duration(days: 6));
      final t = _ventasValidas
          .where((v) =>
              !v.fechaVenta.isBefore(DateTime(ini.year, ini.month, ini.day)) &&
              v.fechaVenta.isBefore(DateTime(fin.year, fin.month, fin.day)
                  .add(const Duration(days: 1))))
          .fold(0.0, (a, v) => a + v.total);
      return MapEntry('${fin.day}/${fin.month}', t);
    });
  }

  /// Más vendidos en los últimos [dias] días (opcionalmente por categoría).
  List<MapEntry<Producto, int>> masVendidos(int dias, {int? categoria}) {
    final desde = DateTime.now().subtract(Duration(days: dias));
    final m = <Producto, int>{};
    for (final v
        in _ventasReales.where((v) => _esVentaKpi(v) && v.fechaVenta.isAfter(desde))) {
      for (final l in v.detalle) {
        if (categoria != null && l.producto.idCategoria != categoria) continue;
        m[l.producto] = (m[l.producto] ?? 0) + l.cantidad;
      }
    }
    final r = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return r;
  }

  List<MapEntry<Producto, int>> masVendidosMes({int? categoria}) {
    final desde = DateTime(DateTime.now().year, DateTime.now().month);
    final m = <Producto, int>{};
    for (final v in _ventasReales
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))) {
      for (final l in v.detalle) {
        if (categoria != null && l.producto.idCategoria != categoria) continue;
        m[l.producto] = (m[l.producto] ?? 0) + l.cantidad;
      }
    }
    final r = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return r;
  }

  double ingresosProductoMes(Producto producto) {
    final desde = DateTime(DateTime.now().year, DateTime.now().month);
    return _ventasReales
        .where((v) => _esVentaKpi(v) && !v.fechaVenta.isBefore(desde))
        .expand((v) => v.detalle)
        .where((l) => l.producto.id == producto.id)
        .fold(0.0, (total, l) => total + l.cantidad * l.precioUnitario);
  }

  Reporte reporte(String tipo, int dias) {
    final desde = DateTime.now().subtract(Duration(days: dias));
    switch (tipo) {
      case 'Compras':
        final m = <String, List<Compra>>{};
        for (final c in _comprasReales.where((c) =>
            c.fecha.isAfter(desde) &&
            (c.estado == 'Pendiente' ||
                c.estado == 'En tránsito' ||
                c.estado == 'Recibida'))) {
          m.putIfAbsent(c.proveedor.nombre, () => []).add(c);
        }
        final filas = m.entries
            .map<List<Object>>((e) => [
                  e.key,
                  '${e.value.length}',
                  e.value.fold<double>(0.0, (a, c) => a + c.total)
                ])
            .toList()
          ..sort((a, b) => (b[2] as double).compareTo(a[2] as double));
        final total = filas.fold(0.0, (a, f) => a + (f[2] as double));
        return Reporte(
            'Reporte de compras',
            ['Proveedor', '# Compras', 'Valor invertido'],
            filas,
            [
              MapEntry('Total invertido', money(total)),
              MapEntry(
                  'Compras',
                  filas
                      .fold(0, (a, f) => a + int.parse(f[1] as String))
                      .toString())
            ],
            money: const {2});
      case 'Productos por categoría':
        final filas = categorias.map((c) {
          final vendidas =
              masVendidos(dias, categoria: c.id).fold(0, (a, e) => a + e.value);
          final stock = productos
              .where((p) => p.idCategoria == c.id)
              .fold(0, (a, p) => a + p.existencias);
          return [c.nombre, '$vendidas', '$stock'];
        }).toList();
        return Reporte('Productos por categoría',
            ['Categoría', 'Vendidas', 'Existencias'], filas, const []);
      default:
        final vs =
            _ventasValidas.where((v) => v.fechaVenta.isAfter(desde)).toList();
        final m = <String, List<Venta>>{};
        for (final v in vs) {
          m
              .putIfAbsent(
                  '${v.fechaVenta.day.toString().padLeft(2, '0')}/${v.fechaVenta.month.toString().padLeft(2, '0')}',
                  () => [])
              .add(v);
        }
        final filas = m.entries
            .map<List<Object>>((e) => [
                  e.key,
                  '${e.value.length}',
                  e.value.fold<double>(0.0, (a, v) => a + v.total)
                ])
            .toList();
        final total = vs.fold(0.0, (a, v) => a + v.total);
        return Reporte(
            'Reporte de ventas',
            ['Fecha', '# Ventas', 'Total'],
            filas,
            [
              MapEntry('Total ventas', money(total)),
              MapEntry('Transacciones', vs.length.toString())
            ],
            money: const {2});
    }
  }

}

class Reporte {
  final String titulo;
  final List<String> columnas;
  final List<List<Object>> filas;
  final List<MapEntry<String, String>> resumen; // valores numéricos como String
  final Set<int> money;
  Reporte(this.titulo, this.columnas, this.filas, this.resumen,
      {this.money = const {}});
}

class DashboardMetric {
  final int cantidad;
  final double valor;
  final double costo;

  const DashboardMetric({this.cantidad = 0, this.valor = 0, this.costo = 0});

  double get margen => valor - costo;
  double get margenPorcentaje => valor == 0 ? 0 : margen * 100 / valor;
}

final store = AppStore();
