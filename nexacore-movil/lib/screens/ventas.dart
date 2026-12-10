import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'forms.dart';
import 'pickers.dart';

// ═══════════════════════ LISTADO VENTAS / PEDIDOS (HU_M31, HU_M32, HU_M34) ═══════════════════════

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key});
  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  String _q = '';
  String _estado = 'Todos';
  String _origen = 'Todos';
  DateTimeRange? _rango;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final t = _q.toLowerCase().trim();
          final items = store.ventas.where((v) {
            if (_estado != 'Todos' && v.estado != _estado) return false;
            if (_origen != 'Todos' && (_origen == 'WEB') != v.esVentaWeb) {
              return false;
            }
            if (!enRango(v.fechaVenta, _rango)) return false;
            if (t.isEmpty) return true;
            return v.cliente.nombre.toLowerCase().contains(t) ||
                '${v.id}' == t.replaceAll('#', '') ||
                fdate(v.fechaVenta).contains(t) ||
                fdate(v.fechaPedido).contains(t);
          }).toList()
            ..sort((a, b) {
              final d = b.fechaVenta.compareTo(a.fechaVenta);
              return d != 0 ? d : b.id.compareTo(a.id);
            });
          return Scaffold(
            appBar: AppBar(
              title: const Text('Ventas / Pedidos'),
              actions: [
                if (store.ventas.where((v) => v.pendienteAprobacion).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: NX.warn,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${store.ventas.where((v) => v.pendienteAprobacion).length} pendientes',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            floatingActionButton: FloatingActionButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const VentaFormScreen())),
              child: const Icon(Icons.add),
            ),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Column(children: [
                  SearchBarNx(
                      hint: 'Buscar por N.º, cliente o fecha',
                      onChanged: (v) => setState(() => _q = v)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: PopupMenuButton<String>(
                        tooltip: 'Filtrar por estado',
                        offset: const Offset(0, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 12,
                        padding: EdgeInsets.zero,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF11162B)
                            : NX.surface,
                        onSelected: (value) => setState(() => _estado = value),
                        itemBuilder: (_) => [
                          ...[
                            ('Todos', Icons.check_circle),
                            ('Pendiente', Icons.schedule),
                            ('Aprobada', Icons.check_circle),
                            ('En proceso', Icons.sync),
                            ('Finalizada', Icons.verified),
                            ('Cancelada', Icons.block),
                            ('Borrador', Icons.edit_note),
                          ].map((entry) => PopupMenuItem<String>(
                                value: entry.$1,
                                height: 42,
                                child: Row(children: [
                                  Icon(
                                    entry.$2,
                                    size: 20,
                                    color: entry.$1 == 'Todos'
                                        ? NX.blue
                                        : entry.$1 == 'Rechazada' ||
                                                entry.$1 == 'Cancelada'
                                            ? NX.danger
                                            : entry.$1 == 'Pendiente' ||
                                                    entry.$1 ==
                                                        'Pendiente de aprobación'
                                                ? NX.warn
                                                : entry.$1 == 'En proceso'
                                                    ? NX.sky
                                                    : NX.ok,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      entry.$1 == 'Todos'
                                          ? 'Todos los estados'
                                          : entry.$1,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  if (_estado == entry.$1)
                                    const Icon(Icons.check,
                                        size: 18, color: NX.blue),
                                ]),
                              )),
                        ],
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? Theme.of(context)
                                        .inputDecorationTheme
                                        .fillColor
                                    : NX.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFF29324D)
                                  : NX.border,
                            ),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Text(
                                _estado == 'Todos'
                                    ? 'Todos los estados'
                                    : _estado,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            const Icon(Icons.arrow_drop_down),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PopupMenuButton<String>(
                        tooltip: 'Filtrar por origen',
                        offset: const Offset(0, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 12,
                        padding: EdgeInsets.zero,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF11162B)
                            : NX.surface,
                        onSelected: (value) => setState(() => _origen = value),
                        itemBuilder: (_) => [
                          for (final entry in const [
                            ('Todos', Icons.language),
                            ('POS', Icons.storefront),
                            ('WEB', Icons.public),
                          ])
                            PopupMenuItem<String>(
                              value: entry.$1,
                              height: 42,
                              child: Row(children: [
                                Icon(entry.$2, size: 20, color: NX.blue),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    entry.$1 == 'Todos'
                                        ? 'Todos los orígenes'
                                        : entry.$1,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (_origen == entry.$1)
                                  const Icon(Icons.check,
                                      size: 18, color: NX.blue),
                              ]),
                            ),
                        ],
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? Theme.of(context)
                                        .inputDecorationTheme
                                        .fillColor
                                    : NX.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFF29324D)
                                  : NX.border,
                            ),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Text(
                                _origen == 'Todos'
                                    ? 'Todos los orígenes'
                                    : _origen,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            const Icon(Icons.arrow_drop_down),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: DateRangeChip(
                          value: _rango,
                          onChanged: (r) => setState(() => _rango = r))),
                ]),
              ),
              Expanded(
                child: PagedList<Venta>(
                  items: items,
                  emptyMessage: 'No se encontraron ventas con ese criterio.',
                  onRefresh: () => refrescarDatos(context),
                  itemBuilder: (context, v) => NxCard(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => VentaDetalleScreen(v))),
                    child: Column(children: [
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${numeroVenta(v)} · ${v.cliente.nombre}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(
                                        'Venta: ${fdate(v.fechaVenta)} · Pedido: ${fdate(v.fechaPedido)}',
                                        style: const TextStyle(
                                            color: NX.muted, fontSize: 12)),
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      Icon(
                                          v.esVentaWeb
                                              ? Icons.language
                                              : Icons.point_of_sale,
                                          size: 14,
                                          color: v.esVentaWeb
                                              ? NX.purple
                                              : NX.blue),
                                      const SizedBox(width: 4),
                                      Text(etiquetaOrigen(v),
                                          style: TextStyle(
                                              color: v.esVentaWeb
                                                  ? NX.purple
                                                  : NX.blue,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800)),
                                      const SizedBox(width: 10),
                                      Text(money(v.total),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13)),
                                    ]),
                                  ]),
                            ),
                            EstadoChip(v.estado),
                          ]),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        if (v.tieneComprobante)
                          const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(Icons.attach_file,
                                  size: 18, color: NX.muted)),
                        IconButton(
                          tooltip: 'Ver detalle',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.visibility_outlined,
                              color: NX.blue),
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => VentaDetalleScreen(v))),
                        ),
                        if (v.estado != 'Finalizada' &&
                            v.estado != 'Cancelada' &&
                            !v.esBorrador)
                          IconButton(
                            tooltip: 'Cambiar estado',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.sync_alt, color: NX.blue),
                            onPressed: () => cambiarEstadoVentaFlow(context, v),
                          ),
                      ]),
                    ]),
                  ),
                ),
              ),
            ]),
          );
        },
      );
}

/// N.º visible de la venta (las que aún no se cobran no tienen número).
String numeroVenta(Venta v) => v.esBorrador ? '(sin cobrar)' : '#${v.id}';

String etiquetaOrigen(Venta v) => switch (v.origen) {
      'Tienda virtual' => 'VENTA WEB',
      'Panel web' => 'PANEL WEB',
      _ => 'VENTA POS',
    };

// ═══════════════════════ REGISTRAR VENTA · ENCABEZADO (HU_M26, HU_M27, HU_M28) ═══════════════════════

class VentaFormScreen extends StatefulWidget {
  const VentaFormScreen({super.key});
  @override
  State<VentaFormScreen> createState() => _VentaFormState();
}

class _VentaFormState extends State<VentaFormScreen> {
  final _form = GlobalKey<FormState>();
  Cliente? _cliente;
  DateTime _fPedido = DateTime.now();
  DateTime _fVenta = DateTime.now();
  String? _dep;
  String? _mun;
  String? _metodo;
  ArchivoLocal? _comprobante;
  final _clienteCtrl = TextEditingController();
  final _dir = TextEditingController();
  late final _fpCtrl = TextEditingController(text: fdate(_fPedido));
  late final _fvCtrl = TextEditingController(text: fdate(_fVenta));

  Future<void> _elegirCliente() async {
    final c = await pickFrom<Cliente>(
      context,
      title: 'Selecciona el cliente',
      items: store.clientes,
      label: (e) => e.nombre,
      sub: (e) => 'Doc. ${e.documento} · ${e.telefono}',
      footer: Builder(
        builder: (ctx) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton.icon(
            onPressed: () async {
              final nuevo = await nuevoClienteSheet(ctx);
              if (nuevo != null && ctx.mounted) Navigator.pop(ctx, nuevo);
            },
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Registrar cliente nuevo'),
          ),
        ),
      ),
    );
    if (c != null) {
      setState(() {
        _cliente = c;
        _clienteCtrl.text = c.nombre;
        // Precarga los datos de envío registrados del cliente.
        if (departamentos.containsKey(c.departamento)) {
          _dep = c.departamento;
          _mun = departamentos[c.departamento]!.contains(c.municipio)
              ? c.municipio
              : null;
        }
        if (_dir.text.trim().isEmpty && c.direccion.isNotEmpty) {
          _dir.text = c.direccion;
        }
      });
    }
  }

  Future<void> _fecha(bool pedido) async {
    final d = await pickDate(context, pedido ? _fPedido : _fVenta);
    if (d == null) return;
    setState(() {
      if (pedido) {
        _fPedido = d;
        _fpCtrl.text = fdate(d);
      } else {
        _fVenta = d;
        _fvCtrl.text = fdate(d);
      }
    });
  }

  Future<void> _adjuntar() async {
    final n = await adjuntarComprobanteSheet(context);
    if (n != null) setState(() => _comprobante = n);
  }

  void _registrar() {
    if (!_form.currentState!.validate()) return;
    final v = store.crearVenta(
      cliente: _cliente!,
      fechaPedido: _fPedido,
      fechaVenta: _fVenta,
      departamento: _dep!,
      municipio: _mun!,
      direccion: _dir.text.trim(),
      metodo: _metodo!,
      ivaPct: store.ivaServidor,
      comprobante: _comprobante,
    );
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => VentaDetalleScreen(v)));
  }

  @override
  void dispose() {
    _clienteCtrl.dispose();
    _dir.dispose();
    _fpCtrl.dispose();
    _fvCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Registrar venta')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            NxField(
              label: 'Cliente',
              controller: _clienteCtrl,
              readOnly: true,
              hint: 'Selecciona un cliente',
              onTap: _elegirCliente,
              suffix: const Icon(Icons.arrow_drop_down),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Selecciona un cliente' : null,
            ),
            if (_cliente != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: NX.pill, borderRadius: BorderRadius.circular(12)),
                child: Text(
                    'Doc. ${_cliente!.documento} · Tel. ${_cliente!.telefono} · ${_cliente!.canal}',
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: NX.blue,
                        fontWeight: FontWeight.w600)),
              ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: NxField(
                      label: 'Fecha pedido',
                      controller: _fpCtrl,
                      readOnly: true,
                      onTap: () => _fecha(true),
                      suffix: const Icon(Icons.calendar_today, size: 18),
                      validator: (v) => reqd(v))),
              const SizedBox(width: 10),
              Expanded(
                  child: NxField(
                      label: 'Fecha venta',
                      controller: _fvCtrl,
                      readOnly: true,
                      onTap: () => _fecha(false),
                      suffix: const Icon(Icons.calendar_today, size: 18),
                      validator: (v) => reqd(v))),
            ]),
            NxDropdown<String>(
              label: 'Departamento',
              value: _dep,
              hint: 'Selecciona',
              items: departamentos.keys
                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                  .toList(),
              onChanged: (v) => setState(() {
                _dep = v;
                _mun = null; // listas dependientes (CA_M28_02)
              }),
              validator: (v) => v == null ? 'Selecciona un departamento' : null,
            ),
            NxDropdown<String>(
              label: 'Municipio',
              value: _mun,
              hint:
                  _dep == null ? 'Primero elige el departamento' : 'Selecciona',
              items: (departamentos[_dep] ?? const <String>[])
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: _dep == null ? null : (v) => setState(() => _mun = v),
              validator: (v) => v == null ? 'Selecciona un municipio' : null,
            ),
            NxField(
                label: 'Dirección de envío',
                controller: _dir,
                validator: (v) => reqd(v)),
            NxDropdown<String>(
              label: 'Método de pago',
              value: _metodo,
              hint: 'Selecciona',
              items: metodosPago
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setState(() => _metodo = v),
              validator: (v) => v == null ? 'Selecciona un método' : null,
            ),
            OutlinedButton.icon(
              onPressed: _adjuntar,
              icon: Icon(
                  _comprobante == null ? Icons.attach_file : Icons.check_circle,
                  color: _comprobante == null ? null : NX.ok),
              label: Text(_comprobante?.nombre ??
                  'Adjuntar comprobante de pago (opcional)'),
            ),
            const SizedBox(height: 14),
            GradientButton(
                label: 'Registrar y agregar productos',
                icon: Icons.arrow_forward,
                onPressed: _registrar),
          ]),
        ),
      );
}

/// Formulario rápido de cliente (HU_M27). Devuelve el cliente creado.
Future<Cliente?> nuevoClienteSheet(BuildContext context) {
  final form = GlobalKey<FormState>();
  final nombre = TextEditingController();
  final apellido = TextEditingController();
  final doc = TextEditingController();
  final tel = TextEditingController();
  final correo = TextEditingController();
  String canal = 'WhatsApp';
  String? letras(String? v, {bool obligatorio = true}) {
    if (v == null || v.trim().isEmpty) {
      return obligatorio ? 'Campo obligatorio' : null;
    }
    return RegExp(r"^[A-Za-zÁÉÍÓÚáéíóúÑñÜü' ]+$").hasMatch(v.trim())
        ? null
        : 'Solo puede tener letras';
  }

  return showModalBottomSheet<Cliente>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 18, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Registrar cliente',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  NxField(
                      label: 'Nombre', controller: nombre, validator: letras),
                  NxField(
                      label: 'Apellido',
                      controller: apellido,
                      requiredMark: false,
                      validator: (v) => letras(v, obligatorio: false)),
                  NxField(
                    label: 'Documento',
                    controller: doc,
                    keyboard: TextInputType.number,
                    formatters: [onlyDigits],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Campo obligatorio';
                      }
                      if (v.length < 6 || v.length > 15) {
                        return 'Entre 6 y 15 dígitos';
                      }
                      return store.documentoExiste(v)
                          ? 'Ya existe un cliente con este documento'
                          : null;
                    },
                  ),
                  NxField(
                      label: 'Teléfono',
                      controller: tel,
                      keyboard: TextInputType.phone,
                      formatters: [onlyDigits],
                      validator: (v) => reqd(v) ??
                          ((v!.length < 7 || v.length > 12)
                              ? 'Entre 7 y 12 dígitos'
                              : null)),
                  NxField(
                      label: 'Correo electrónico',
                      controller: correo,
                      keyboard: TextInputType.emailAddress,
                      requiredMark: false,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? null
                          : validEmail(v)),
                  NxDropdown<String>(
                    label: 'Canal de contacto preferido',
                    value: canal,
                    items: ['WhatsApp', 'Llamada', 'Correo']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setS(() => canal = v!),
                  ),
                  GradientButton(
                    label: 'Guardar cliente',
                    onPressed: () async {
                      if (!form.currentState!.validate()) return;
                      final c = await conCarga(
                          ctx,
                          () => store.agregarCliente(
                              nombre: nombre.text,
                              apellido: apellido.text,
                              documento: doc.text,
                              telefono: tel.text,
                              canal: canal,
                              correo: correo.text),
                          exito: 'Cliente registrado.');
                      if (c != null && ctx.mounted) Navigator.pop(ctx, c);
                    },
                  ),
                ]),
          ),
        ),
      ),
    ),
  );
}

// ═══════════════════════ CAMBIO DE ESTADO / ANULACIÓN (HU_M36, HU_M37) ═══════════════════════

Future<void> cambiarEstadoVentaFlow(BuildContext context, Venta v) async {
  if (v.esBorrador) {
    snack(context, 'Primero cobra y confirma la venta.', error: true);
    return;
  }
  if (v.estado == 'Finalizada' || v.estado == 'Cancelada') {
    snack(context,
        'Una venta ${v.estado.toLowerCase()} no puede cambiar de estado.',
        error: true);
    return;
  }
  final i = flujoVenta.indexOf(v.estado);
  final siguiente = flujoVenta[i + 1];
  final nuevo = await showModalBottomSheet<String>(
    context: context,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 14),
        Text('Venta #${v.id} · estado actual: ${v.estado}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        ListTile(
          leading: Icon(Icons.arrow_circle_right_outlined,
              color: EstadoChip.colorOf(siguiente)),
          title: Text('Pasar a "$siguiente"'),
          onTap: () => Navigator.pop(context, siguiente),
        ),
        ListTile(
          leading: const Icon(Icons.cancel_outlined, color: NX.danger),
          title:
              const Text('Cancelar venta', style: TextStyle(color: NX.danger)),
          onTap: () => Navigator.pop(context, 'Cancelada'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (nuevo == null || !context.mounted) return;

  if (nuevo == 'Cancelada') {
    final motivo = await motivoDialog(context, 'Cancelar venta #${v.id}');
    if (motivo == null || !context.mounted) return;
    final ok = await confirmDialog(context, '¿Cancelar la venta?',
        v.stockDescontado
            ? 'La venta no se elimina: pasa a "Cancelada" y se restablece el stock de los productos.'
            : 'La venta no se elimina: pasa a "Cancelada". Aún no había descontado stock, así que las existencias no cambian.',
        ok: 'Cancelar venta', danger: true);
    if (!ok || !context.mounted) return;
    await guardar(context, () => store.anularVenta(v, motivo),
        exito: v.stockDescontado
            ? 'Venta #${v.id} cancelada y stock restablecido.'
            : 'Venta #${v.id} cancelada.');
    return;
  }
  final ok = await confirmDialog(
      context, 'Cambiar estado', '¿Pasar la venta #${v.id} a "$nuevo"?');
  if (!ok || !context.mounted) return;
  await guardar(context, () => store.cambiarEstadoVenta(v, nuevo),
      exito: 'Estado actualizado a $nuevo.');
}

// ═══════════════════════ DETALLE / PUNTO DE VENTA (HU_M25, HU_M29, HU_M30, HU_M33, HU_M35) ═══════════════════════

class VentaDetalleScreen extends StatelessWidget {
  final Venta venta;
  const VentaDetalleScreen(this.venta, {super.key});

  Venta get v => store.ventaPorId(venta.id) ?? venta;

  Future<void> _aprobarWeb(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      'Aprobar pedido web',
      v.tieneComprobante
          ? 'Verificaste el pago: el pedido pasará a "Aprobada" para alistarlo y en ese momento se descontarán del stock ${v.detalle.fold<int>(0, (n, l) => n + l.cantidad)} unidad(es).'
          : 'El pedido aún no tiene comprobante de pago. Si lo apruebas, se descontarán del stock ${v.detalle.fold<int>(0, (n, l) => n + l.cantidad)} unidad(es). ¿Aprobarlo de todos modos?',
      ok: 'Aprobar',
    );
    if (!ok || !context.mounted) return;
    await guardar(context, () => store.aprobarVentaWeb(v),
        exito: 'Pedido web #${v.id} aprobado y stock actualizado.');
  }

  Future<void> _rechazarWeb(BuildContext context) async {
    final motivo = await motivoDialog(context, 'Rechazar venta web #${v.id}');
    if (motivo == null || !context.mounted) return;
    final ok = await confirmDialog(
      context,
      '¿Rechazar la venta?',
      'El pedido quedará Cancelado con el motivo del rechazo (el cliente lo verá en la tienda virtual). Como aún no estaba aprobado, el stock no cambia.',
      ok: 'Rechazar',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await guardar(context, () => store.rechazarVentaWeb(v, motivo),
        exito: 'Pedido web #${v.id} rechazado.');
  }

  Future<void> _escanear(BuildContext context) async {
    final code = await scanBarcode(context);
    if (code == null || !context.mounted) return;
    final p = store.porCodigo(code);
    if (p == null) {
      snack(context, 'Código $code no registrado', error: true);
      return;
    }
    final err = store.agregarLineaVenta(v, p, 1); // CA_M25_01: +1 por lectura
    if (err != null) snack(context, err, error: true);
  }

  void _agregar(BuildContext context) => showLineaSheet(
        context,
        venta: true,
        ivaDefault: v.ivaPct,
        onSave: (p, cant, precio, iva) => store.agregarLineaVenta(v, p, cant),
      );

  Future<void> _adjuntar(BuildContext context) async {
    final a = await adjuntarComprobanteSheet(context);
    if (a == null || !context.mounted) return;
    final venta = v;
    await guardar(context, () => store.adjuntarComprobante(venta, a),
        exito: venta.esBorrador
            ? 'Comprobante listo: se subirá al cobrar la venta.'
            : 'Comprobante adjuntado.',
        texto: 'Subiendo comprobante…');
  }

  Future<void> _cobrar(BuildContext context) async {
    if (v.detalle.isEmpty) {
      snack(context, 'Agrega al menos un producto para registrar la venta.',
          error: true);
      return;
    }
    final r = await showModalBottomSheet<(Venta, String?)>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CobroSheet(v),
    );
    if (r == null || !context.mounted) return;
    final (nueva, aviso) = r;
    final nav = Navigator.of(context);
    nav.pushReplacement(
        MaterialPageRoute(builder: (_) => VentaDetalleScreen(nueva)));
    final ctx = nav.context;
    snack(ctx, aviso ?? 'Pago confirmado. Venta #${nueva.id} registrada y stock actualizado.',
        error: aviso != null);
    final imprimir = await confirmDialog(
        ctx, 'Comprobante', '¿Imprimir el comprobante por Bluetooth?',
        ok: 'Imprimir');
    if (imprimir && ctx.mounted) imprimirComprobante(ctx, nueva);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final v = this.v;
          return Scaffold(
          appBar: AppBar(
            title: Text(v.esBorrador ? 'Nueva venta' : 'Detalle venta #${v.id}'),
            actions: [
              if (v.esBorrador)
                IconButton(
                    tooltip: 'Descartar venta',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final ok = await confirmDialog(context, 'Descartar venta',
                          'La venta aún no se ha cobrado y se eliminará.',
                          ok: 'Descartar', danger: true);
                      if (!ok || !context.mounted) return;
                      await store.anularVenta(v, '');
                      if (context.mounted) Navigator.pop(context);
                    }),
              if (!v.esBorrador &&
                  v.estado != 'Finalizada' &&
                  v.estado != 'Cancelada')
                IconButton(
                    tooltip: 'Cambiar estado',
                    icon: const Icon(Icons.sync_alt),
                    onPressed: () => cambiarEstadoVentaFlow(context, v)),
            ],
          ),
          body: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                NxCard(
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                          child: Text(v.cliente.nombre,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15))),
                      EstadoChip(v.estado),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      const Expanded(
                          child: Text('Origen',
                              style: TextStyle(color: NX.muted, fontSize: 12))),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: v.esVentaWeb
                              ? NX.purple.withAlpha(28)
                              : NX.blue.withAlpha(28),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          etiquetaOrigen(v),
                          style: TextStyle(
                            color: v.esVentaWeb ? NX.purple : NX.blue,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ]),
                    KeyValue('Fecha pedido', fdate(v.fechaPedido)),
                    KeyValue('Fecha venta', fdate(v.fechaVenta)),
                    KeyValue('Envío',
                        '${v.direccion}\n${v.municipio}, ${v.departamento}'),
                    KeyValue('Método de pago', v.metodoPago),
                    if (v.responsable != null)
                      KeyValue('Responsable', v.responsable!),
                    if (v.motivoAnulacion != null)
                      KeyValue('Motivo cancelación', v.motivoAnulacion!),
                    if (v.motivoRechazo != null)
                      KeyValue('Motivo rechazo', v.motivoRechazo!),
                    if (v.aprobadoPor != null)
                      KeyValue('Aprobada por',
                          '${v.aprobadoPor} · ${v.fechaAprobacion == null ? '' : fdate(v.fechaAprobacion!)}'),
                  ]),
                ),
                SectionTitle('Productos',
                    trailing: v.editable
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                                tooltip: 'Escanear',
                                icon: const Icon(Icons.qr_code_scanner,
                                    color: NX.blue),
                                onPressed: () => _escanear(context)),
                            TextButton.icon(
                                onPressed: () => _agregar(context),
                                icon: const Icon(Icons.add),
                                label: const Text('Agregar')),
                          ])
                        : null),
                if (v.detalle.isEmpty)
                  const NxCard(
                      child: Text(
                          'Escanea o busca productos para agregarlos a la venta.',
                          style: TextStyle(color: NX.muted)))
                else
                  ...v.detalle.map((l) => NxCard(
                        child: Row(children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(l.producto.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5)),
                                  const SizedBox(height: 3),
                                  Text(
                                      '${money(l.precioUnitario)} · IVA ${ivaLabel(l.ivaPct)}',
                                      style: const TextStyle(
                                          color: NX.muted, fontSize: 12)),
                                  Text('Subtotal: ${money(l.subtotal)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5)),
                                ]),
                          ),
                          if (v.editable)
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => store.cambiarCantidadLinea(
                                      v, l, l.cantidad - 1)),
                              Text('${l.cantidad}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16)),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.add_circle_outline,
                                    color: NX.blue),
                                onPressed: () {
                                  if (l.cantidad + 1 > l.producto.existencias) {
                                    snack(context,
                                        'Solo hay ${l.producto.existencias} unidades disponibles.',
                                        error: true);
                                  } else {
                                    store.cambiarCantidadLinea(
                                        v, l, l.cantidad + 1);
                                  }
                                },
                              ),
                            ])
                          else
                            Text('× ${l.cantidad}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                        ]),
                      )),
                const SectionTitle('Comprobante de pago'),
                NxCard(
                  onTap: v.tieneComprobante
                      ? () => verComprobante(context, v)
                      : null,
                  child: Row(children: [
                    Icon(
                        v.tieneComprobante
                            ? Icons.description_outlined
                            : Icons.report_gmailerrorred_outlined,
                        color: v.tieneComprobante ? NX.blue : NX.muted),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(
                            v.comprobanteLocal?.nombre ??
                                (v.comprobante != null
                                    ? 'Comprobante adjunto · toca para verlo'
                                    : 'Sin comprobante adjunto'),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: v.tieneComprobante
                                    ? Theme.of(context).colorScheme.onSurface
                                    : NX.muted))),
                    if (v.estado != 'Cancelada')
                      TextButton(
                          onPressed: () => _adjuntar(context),
                          child: Text(v.tieneComprobante
                              ? 'Reemplazar'
                              : 'Adjuntar')),
                  ]),
                ),
                if (!v.esBorrador && v.estado != 'Cancelada')
                  OutlinedButton.icon(
                      onPressed: () => imprimirComprobante(context, v),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('Reimprimir comprobante (Bluetooth)')),
                if (v.historial.isNotEmpty) ...[
                  const SectionTitle('Historial de estados'),
                  HistorialCard(v.historial),
                ],
              ]),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(15),
                      blurRadius: 12,
                      offset: const Offset(0, -4))
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  KeyValue('Subtotal', money(v.subtotal)),
                  KeyValue('IVA', money(v.iva)),
                  Row(children: [
                    const Expanded(
                        child: Text('Total',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16))),
                    Text(money(v.total),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: NX.blue)),
                  ]),
                  if (v.editable) ...[
                    const SizedBox(height: 10),
                    GradientButton(
                        label: 'Cobrar y confirmar',
                        icon: Icons.payments_outlined,
                        onPressed: () => _cobrar(context)),
                  ],
                  if (v.pendienteAprobacion) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _rechazarWeb(context),
                          icon: const Icon(Icons.close),
                          label: const Text('Rechazar'),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: NX.danger),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _aprobarWeb(context),
                          icon: const Icon(Icons.check),
                          label: const Text('Aprobar'),
                          style: FilledButton.styleFrom(backgroundColor: NX.ok),
                        ),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
          ]),
        );
        },
      );
}

class _CobroSheet extends StatefulWidget {
  final Venta v;
  const _CobroSheet(this.v);
  @override
  State<_CobroSheet> createState() => _CobroSheetState();
}

class _CobroSheetState extends State<_CobroSheet> {
  late String _metodo = widget.v.metodoPago;
  bool _procesando = false;
  String? _error;

  Future<void> _pagar() async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    // Pasarela simulada (PSE / Nequi / tarjeta); el registro de la venta es real.
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final aprobado = store.procesarPago(widget.v, _metodo);
    if (!aprobado) {
      // CA_M29_04: pago rechazado → permitir otro método
      setState(() {
        _procesando = false;
        _error =
            'Pago rechazado por la entidad. Intenta de nuevo o usa otro método de pago.';
      });
      return;
    }
    try {
      final r = await store.confirmarCobro(widget.v);
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _procesando = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.v;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 18, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Resumen de cobro',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              ...v.detalle.map((l) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Expanded(
                          child: Text('${l.cantidad} × ${l.producto.nombre}',
                              style: const TextStyle(fontSize: 13))),
                      Text(money(l.total),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  )),
              const Divider(height: 22),
              KeyValue('Subtotal', money(v.subtotal)),
              KeyValue('IVA', money(v.iva)),
              Row(children: [
                const Expanded(
                    child: Text('Total a pagar',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16))),
                Text(money(v.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: NX.blue)),
              ]),
              const SizedBox(height: 14),
              const Text('Método de pago',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: metodosPago
                    .map((m) => ChoiceChip(
                        label: Text(m),
                        selected: _metodo == m,
                        onSelected: _procesando
                            ? null
                            : (_) => setState(() => _metodo = m)))
                    .toList(),
              ),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: NX.danger.withAlpha(20),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!,
                      style: const TextStyle(
                          color: NX.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 16),
              GradientButton(
                  label: 'Confirmar pago',
                  icon: Icons.lock_outline,
                  loading: _procesando,
                  onPressed: _pagar),
            ]),
      ),
    );
  }
}
