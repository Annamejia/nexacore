import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'forms.dart';
import 'inventario.dart';
import 'pickers.dart';

/// Estados de una compra (iguales en la web): Pendiente → En tránsito → Recibida, o Anulada.
/// El stock sube cuando la compra queda Recibida; anular una Recibida lo resta.
bool puedeCambiarEstado(Compra c) => !c.esBorrador && c.estado != 'Anulada';

Future<void> cambiarEstadoCompraFlow(BuildContext context, Compra c) async {
  final opciones = <(String, IconData, Color, String)>[
    if (c.estado == 'Pendiente')
      (
        'En tránsito',
        Icons.local_shipping_outlined,
        NX.blue,
        'El proveedor ya despachó la mercancía. Aún no suma al stock.'
      ),
    if (c.recepcionable)
      (
        'Recibida',
        Icons.inventory_2_outlined,
        NX.ok,
        'Aceptar la mercancía: cuentas lo que llegó y se suma al stock.'
      ),
    if (c.anulable)
      (
        'Anulada',
        Icons.block,
        NX.danger,
        c.estado == 'Recibida'
            ? 'Anula la compra y resta del stock lo que ingresó.'
            : 'Anula la compra. No había movido el stock.'
      ),
  ];
  if (opciones.isEmpty) {
    snack(context, 'Esta compra ya no tiene cambios de estado posibles.');
    return;
  }
  final nuevo = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cambiar estado · compra ${numeroCompra(c)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 6),
              Row(children: [
                const Text('Estado actual: ',
                    style: TextStyle(color: NX.muted)),
                EstadoChip(c.estado),
              ]),
              const SizedBox(height: 4),
              const Text('Flujo: Pendiente → En tránsito → Recibida',
                  style: TextStyle(color: NX.muted, fontSize: 12)),
              const SizedBox(height: 10),
              for (final o in opciones)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(o.$2, color: o.$3),
                    title: Text(
                        o.$1 == 'Recibida'
                            ? 'Recibir mercancía'
                            : o.$1 == 'Anulada'
                                ? 'Anular compra'
                                : 'Marcar en tránsito',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(o.$4),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, o.$1),
                  ),
                ),
            ]),
      ),
    ),
  );
  if (nuevo == null || !context.mounted) return;
  switch (nuevo) {
    case 'En tránsito':
      final ok = await confirmDialog(context, 'Marcar en tránsito',
          '¿La compra ${numeroCompra(c)} ya fue despachada por el proveedor?',
          ok: 'Marcar en tránsito');
      if (!ok || !context.mounted) return;
      await guardar(context, () => store.marcarEnTransito(c),
          exito: 'La compra ${numeroCompra(c)} quedó En tránsito.');
    case 'Recibida':
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => RecepcionDetalleScreen(c)));
    case 'Anulada':
      await anularCompraFlow(context, c);
  }
}

/// Anulación de compra: motivo obligatorio + confirmación (HU_M24).
Future<void> anularCompraFlow(BuildContext context, Compra c) async {
  if (!c.anulable) {
    snack(context, 'La compra ya está anulada.', error: true);
    return;
  }
  if (c.esBorrador) {
    final ok = await confirmDialog(context, 'Descartar borrador',
        'El borrador de la compra aún no se ha guardado en el servidor y se eliminará.',
        ok: 'Descartar', danger: true);
    if (!ok || !context.mounted) return;
    await store.anularCompra(c, '');
    if (context.mounted) {
      snack(context, 'Borrador descartado.');
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
    return;
  }
  final motivo = await motivoDialog(context, 'Anular compra #${c.id}');
  if (motivo == null || !context.mounted) return;
  final ok = await confirmDialog(
      context,
      '¿Anular la compra?',
      c.estado == 'Recibida'
          ? 'La compra queda como "Anulada" con su detalle y el motivo, y se restan del stock las unidades que ingresó. Si esas unidades ya se vendieron, no se podrá anular.'
          : 'La compra no se elimina: queda como "Anulada" con su detalle y el motivo. Aún no había ingresado mercancía, así que el stock no cambia.',
      ok: 'Anular compra',
      danger: true);
  if (!ok || !context.mounted) return;
  await guardar(context, () => store.anularCompra(c, motivo),
      exito: 'Compra #${c.id} anulada.');
}

/// N.º visible de la compra (los borradores aún no tienen número).
String numeroCompra(Compra c) => c.esBorrador ? '(borrador)' : '#${c.id}';

// ═══════════════════════ LISTADO (HU_M18, HU_M19) ═══════════════════════

class ComprasScreen extends StatefulWidget {
  const ComprasScreen({super.key});
  @override
  State<ComprasScreen> createState() => _ComprasScreenState();
}

class _ComprasScreenState extends State<ComprasScreen> {
  String _q = '';
  int? _prov;
  String _estado = 'Todos';
  DateTimeRange? _rango;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final t = _q.toLowerCase().trim();
          final items = store.compras.where((c) {
            if (_prov != null && c.proveedor.id != _prov) return false;
            if (_estado != 'Todos' && c.estado != _estado) return false;
            if (!enRango(c.fecha, _rango)) return false;
            if (t.isEmpty) return true;
            return c.proveedor.nombre.toLowerCase().contains(t) ||
                '${c.id}' == t.replaceAll('#', '') ||
                fdate(c.fecha).contains(t);
          }).toList()
            ..sort((a, b) {
              final d = b.fecha.compareTo(a.fecha);
              return d != 0 ? d : b.id.compareTo(a.id);
            });
          return Scaffold(
            appBar: AppBar(title: const Text('Compras')),
            floatingActionButton: FloatingActionButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const CompraFormScreen())),
              child: const Icon(Icons.add),
            ),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Column(children: [
                  SearchBarNx(
                      hint: 'Buscar por proveedor, N.º de orden o fecha',
                      onChanged: (v) => setState(() => _q = v)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: PopupMenuButton<int?>(
                        tooltip: 'Filtrar por proveedor',
                        offset: const Offset(0, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 12,
                        padding: EdgeInsets.zero,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF11162B)
                            : NX.surface,
                        onSelected: (value) => setState(() => _prov = value),
                        itemBuilder: (_) => [
                          PopupMenuItem<int?>(
                            value: null,
                            height: 42,
                            child: Row(children: [
                              const Icon(Icons.storefront,
                                  size: 20, color: NX.blue),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text('Todos los proveedores',
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              if (_prov == null)
                                const Icon(Icons.check,
                                    size: 18, color: NX.blue),
                            ]),
                          ),
                          ...store.proveedores.map((p) => PopupMenuItem<int?>(
                                value: p.id,
                                height: 42,
                                child: Row(children: [
                                  const Icon(Icons.storefront,
                                      size: 20, color: NX.blue),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(p.nombre,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                  ),
                                  if (_prov == p.id)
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
                                _prov == null
                                    ? 'Todos los proveedores'
                                    : store.proveedores
                                        .firstWhere((p) => p.id == _prov)
                                        .nombre,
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
                    SizedBox(
                      width: 135,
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
                          for (final entry in const [
                            ('Todos', Icons.description),
                            ('Borrador', Icons.description_outlined),
                            ('Pendiente', Icons.schedule),
                            ('En tránsito', Icons.local_shipping_outlined),
                            ('Recibida', Icons.check_circle),
                            ('Anulada', Icons.close),
                          ])
                            PopupMenuItem<String>(
                              value: entry.$1,
                              height: 42,
                              child: Row(children: [
                                Icon(
                                  entry.$2,
                                  size: 20,
                                  color: entry.$1 == 'Todos'
                                      ? NX.blue
                                      : entry.$1 == 'Anulada'
                                          ? NX.danger
                                          : entry.$1 == 'Recibida'
                                              ? NX.ok
                                              : entry.$1 == 'Pendiente'
                                                  ? NX.warn
                                                  : NX.blue,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    entry.$1,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (_estado == entry.$1)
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
                                _estado,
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
                child: PagedList<Compra>(
                  items: items,
                  emptyMessage: 'No se encontraron compras con ese criterio.',
                  onRefresh: () => refrescarDatos(context),
                  itemBuilder: (context, c) => NxCard(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => CompraDetalleScreen(c))),
                    child: Column(children: [
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.proveedor.nombre,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(
                                        'Orden ${numeroCompra(c)} · ${fdate(c.fecha)}',
                                        style: const TextStyle(
                                            color: NX.muted, fontSize: 12)),
                                    const SizedBox(height: 2),
                                    Text('Total: ${money(c.total)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13)),
                                  ]),
                            ),
                            EstadoChip(c.estado),
                          ]),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        IconButton(
                          tooltip: 'Ver detalle',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.visibility_outlined,
                              color: NX.blue),
                          onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => CompraDetalleScreen(c))),
                        ),
                        if (c.editable)
                          IconButton(
                            tooltip: 'Editar',
                            visualDensity: VisualDensity.compact,
                            icon:
                                const Icon(Icons.edit_outlined, color: NX.blue),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        CompraFormScreen(compra: c))),
                          ),
                        if (puedeCambiarEstado(c))
                          IconButton(
                            tooltip: 'Cambiar estado',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.sync_alt, color: NX.blue),
                            onPressed: () =>
                                cambiarEstadoCompraFlow(context, c),
                          ),
                        if (c.anulable)
                          IconButton(
                            tooltip: c.esBorrador
                                ? 'Descartar borrador'
                                : 'Anular compra',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.block, color: NX.danger),
                            onPressed: () => anularCompraFlow(context, c),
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

// ═══════════════════════ ENCABEZADO DE LA COMPRA (HU_M16 · maestro) ═══════════════════════

class CompraFormScreen extends StatefulWidget {
  final Compra? compra;
  const CompraFormScreen({super.key, this.compra});
  @override
  State<CompraFormScreen> createState() => _CompraFormState();
}

class _CompraFormState extends State<CompraFormScreen> {
  final _form = GlobalKey<FormState>();
  late Proveedor? _prov = widget.compra?.proveedor;
  late DateTime _fecha = widget.compra?.fecha ?? DateTime.now();
  late final _provCtrl = TextEditingController(text: _prov?.nombre ?? '');
  late final _fechaCtrl = TextEditingController(text: fdate(_fecha));

  Future<void> _elegirProv() async {
    final p = await pickFrom<Proveedor>(context,
        title: 'Selecciona el proveedor',
        items: store.proveedores,
        label: (e) => e.nombre,
        sub: (e) => 'NIT ${e.nit}');
    if (p != null) {
      setState(() {
        _prov = p;
        _provCtrl.text = p.nombre;
      });
    }
  }

  Future<void> _elegirFecha() async {
    final d = await pickDate(context, _fecha);
    if (d != null)
      setState(() {
        _fecha = d;
        _fechaCtrl.text = fdate(d);
      });
  }

  Future<void> _continuar() async {
    if (!_form.currentState!.validate()) return;
    final Compra c;
    if (widget.compra != null) {
      c = widget.compra!;
      final ok = await guardar(
          context, () => store.editarEncabezadoCompra(c, _prov!, _fecha));
      if (!ok || !mounted) return;
    } else {
      c = store.crearCompra(_prov!, _fecha);
    }
    // Maestro → detalle (CA_M16_03)
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => CompraDetalleScreen(c)));
  }

  @override
  void dispose() {
    _provCtrl.dispose();
    _fechaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.compra == null
                ? 'Registrar compra'
                : 'Editar compra ${numeroCompra(widget.compra!)}')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            NxField(
              label: 'Proveedor',
              controller: _provCtrl,
              readOnly: true,
              hint: 'Selecciona un proveedor',
              onTap: _elegirProv,
              suffix: const Icon(Icons.arrow_drop_down),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Selecciona un proveedor' : null,
            ),
            NxField(
                label: 'Fecha de compra',
                controller: _fechaCtrl,
                readOnly: true,
                onTap: _elegirFecha,
                suffix: const Icon(Icons.calendar_today, size: 18),
                validator: (v) => reqd(v)),
            const SizedBox(height: 6),
            GradientButton(
                label: 'Continuar al detalle',
                icon: Icons.arrow_forward,
                onPressed: _continuar),
          ]),
        ),
      );
}

// ═══════════════════════ DETALLE DE LA COMPRA (HU_M17, HU_M20, HU_M22) ═══════════════════════

class CompraDetalleScreen extends StatelessWidget {
  final Compra compra;
  const CompraDetalleScreen(this.compra, {super.key});

  Compra get c => store.compraPorId(compra.id) ?? compra;

  void _agregar(BuildContext context) => showLineaSheet(
        context,
        venta: false,
        ivaDefault: .19,
        onSave: (p, cant, precio, iva) {
          guardar(
              context, () => store.agregarLineaCompra(c, p, cant, precio, iva));
          return null;
        },
      );

  Future<void> _formalizar(BuildContext context) async {
    if (c.detalle.isEmpty) {
      snack(context, 'Agrega al menos un producto antes de formalizar.',
          error: true);
      return;
    }
    final ok = await confirmDialog(context, 'Formalizar compra',
        'Total a pagar: ${money(c.total)}. La compra quedará en estado "Pendiente".',
        ok: 'Formalizar');
    if (!ok || !context.mounted) return;
    final nueva = await conCarga(context, () => store.formalizarCompra(c));
    if (nueva == null || !context.mounted) return;
    snack(context, 'Compra #${nueva.id} formalizada: quedó Pendiente.');
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => CompraDetalleScreen(nueva)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = this.c;
          return Scaffold(
            appBar: AppBar(
              title: Text('Detalle compra ${numeroCompra(c)}'),
              actions: [
                if (c.editable)
                  IconButton(
                    tooltip: 'Editar encabezado',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => CompraFormScreen(compra: c))),
                  ),
                if (c.esBorrador)
                  IconButton(
                    tooltip: 'Descartar borrador',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => anularCompraFlow(context, c),
                  ),
              ],
            ),
            body: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  NxCard(
                    child: Column(children: [
                      Row(children: [
                        Expanded(
                            child: Text(c.proveedor.nombre,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15))),
                        EstadoChip(c.estado),
                      ]),
                      const SizedBox(height: 6),
                      KeyValue('Fecha de compra', fdate(c.fecha)),
                      if (c.esBorrador)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                              'Borrador: aún no se ha guardado. Agrega los productos y formalízala.',
                              style: TextStyle(color: NX.muted, fontSize: 12)),
                        ),
                      if (c.fechaRecepcion != null)
                        KeyValue('Recibida el', fdate(c.fechaRecepcion!)),
                      if (c.motivoAnulacion != null)
                        KeyValue('Motivo anulación', c.motivoAnulacion!),
                      if (c.novedad != null) KeyValue('Novedad', c.novedad!),
                    ]),
                  ),
                  if (c.historial.isNotEmpty) ...[
                    const SectionTitle('Historial de estados'),
                    HistorialCard(c.historial),
                  ],
                  SectionTitle('Productos de la compra',
                      trailing: c.editable
                          ? TextButton.icon(
                              onPressed: () => _agregar(context),
                              icon: const Icon(Icons.add),
                              label: const Text('Agregar'))
                          : null),
                  if (c.detalle.isEmpty)
                    const NxCard(
                        child: Text(
                            'Aún no hay productos. Usa "Agregar" para registrar el primero.',
                            style: TextStyle(color: NX.muted)))
                  else
                    ...c.detalle.map((l) => NxCard(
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
                                        '${l.cantidad} × ${money(l.precioUnitario)} · IVA ${ivaLabel(l.ivaPct)}',
                                        style: const TextStyle(
                                            color: NX.muted, fontSize: 12)),
                                    Text('Subtotal: ${money(l.subtotal)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5)),
                                  ]),
                            ),
                            if (c.editable)
                              IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: NX.danger),
                                  onPressed: () => guardar(context,
                                      () => store.quitarLineaCompra(c, l))),
                          ]),
                        )),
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
                    ]),
                child: SafeArea(
                  top: false,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    KeyValue('Subtotal', money(sumSubtotal(c.detalle))),
                    KeyValue('IVA', money(sumIva(c.detalle))),
                    Row(children: [
                      const Expanded(
                          child: Text('Total',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16))),
                      Text(money(c.total),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: NX.blue)),
                    ]),
                    if (c.estado == 'Borrador') ...[
                      const SizedBox(height: 10),
                      GradientButton(
                          label: 'Formalizar',
                          icon: Icons.check,
                          onPressed: () => _formalizar(context)),
                    ],
                    if (puedeCambiarEstado(c)) ...[
                      const SizedBox(height: 10),
                      GradientButton(
                          label: 'Cambiar estado',
                          icon: Icons.sync_alt,
                          onPressed: () => cambiarEstadoCompraFlow(context, c)),
                    ],
                  ]),
                ),
              ),
            ]),
          );
        },
      );
}
