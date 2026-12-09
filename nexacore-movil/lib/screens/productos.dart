import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'categorias.dart';
import 'inventario.dart';
import 'pickers.dart';

/// Listado de productos (HU_M09, HU_M10, HU_M13).
class ProductosScreen extends StatefulWidget {
  const ProductosScreen({super.key});
  @override
  State<ProductosScreen> createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  final _q = TextEditingController();
  String _texto = '';
  int? _cat;
  String _estado = 'Todos';

  Future<void> _escanear() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final p = store.porCodigo(code);
    if (p != null) {
      _q.text = code;
      setState(() => _texto = code);
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => ProductoDetalleScreen(p)));
    } else {
      final ir = await confirmDialog(context, 'Producto no registrado',
          'El código $code no existe. ¿Quieres registrarlo ahora con el código precargado?',
          ok: 'Registrar');
      if (ir && mounted) {
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ProductoFormScreen(codigoInicial: code)));
      }
    }
  }

  Future<void> _toggle(Producto p) async {
    final msg = p.activo
        ? 'El producto dejará de aparecer en la tienda virtual y no podrá agregarse a nuevas ventas. Su histórico se conserva.'
        : 'El producto volverá a estar disponible para la venta.';
    final ok = await confirmDialog(
        context, p.activo ? 'Inactivar producto' : 'Activar producto', msg,
        danger: p.activo);
    if (ok && mounted) {
      final nuevo = p.activo ? 'Inactivo' : 'Activo';
      await guardar(context, () => store.cambiarEstadoProducto(p),
          exito: 'Estado actualizado: $nuevo');
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final filterFillColor =
              Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).inputDecorationTheme.fillColor
                  : NX.surface;
          final t = _texto.toLowerCase();
          final items = store.productos.where((p) {
            if (_cat != null && p.idCategoria != _cat) return false;
            if (_estado != 'Todos' && p.estado != _estado) return false;
            if (t.isEmpty) return true;
            return p.nombre.toLowerCase().contains(t) ||
                p.codigoBarras.contains(t) ||
                store.categoriaNombre(p.idCategoria).toLowerCase().contains(t);
          }).toList();
          return Scaffold(
            appBar: AppBar(
              title: const Text('Productos'),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Opciones',
                  icon: const Icon(Icons.more_vert),
                  offset: const Offset(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 12,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF11162B)
                      : NX.surface,
                  onSelected: (v) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => switch (v) {
                        'recepcion' => const RecepcionListScreen(),
                        'ciego' => const InventarioCiegoScreen(),
                        _ => const CategoriasScreen(),
                      },
                    ),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'recepcion',
                        height: 48,
                        child: Row(children: [
                          Icon(Icons.shopping_bag_outlined,
                              size: 21, color: NX.blue),
                          SizedBox(width: 12),
                          Expanded(
                              child: Text('Recepcionar mercancía',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700))),
                        ])),
                    PopupMenuItem(
                        value: 'ciego',
                        height: 48,
                        child: Row(children: [
                          Icon(Icons.inventory_2_outlined,
                              size: 21, color: NX.blue),
                          SizedBox(width: 12),
                          Expanded(
                              child: Text('Inventario ciego',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700))),
                        ])),
                    PopupMenuItem(
                        value: 'categorias',
                        height: 48,
                        child: Row(children: [
                          Icon(Icons.bar_chart_rounded,
                              size: 21, color: NX.blue),
                          SizedBox(width: 12),
                          Expanded(
                              child: Text('Administrar categorías',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700))),
                        ])),
                  ],
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const ProductoFormScreen())),
              child: const Icon(Icons.add),
            ),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: Column(children: [
                  SearchBarNx(
                      hint: 'Buscar por nombre, código o categoría',
                      controller: _q,
                      onChanged: (v) => setState(() => _texto = v),
                      onScan: _escanear),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: PopupMenuButton<int?>(
                        tooltip: 'Filtrar categorías',
                        offset: const Offset(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        elevation: 12,
                        padding: EdgeInsets.zero,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF11162B)
                            : NX.surface,
                        onSelected: (value) => setState(() => _cat = value),
                        itemBuilder: (_) => [
                          PopupMenuItem<int?>(
                            enabled: false,
                            height: 42,
                            child: Row(children: [
                              const Icon(Icons.filter_alt,
                                  size: 22, color: NX.blue),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text('Filtros',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16)),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Cerrar',
                                icon: const Icon(Icons.close,
                                    size: 21, color: NX.muted),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ]),
                          ),
                          for (final category in [
                            null,
                            ...store.categorias.map((c) => c.id),
                          ])
                            PopupMenuItem<int?>(
                              value: category,
                              height: 42,
                              child: Row(children: [
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: Checkbox(
                                    value: category == null
                                        ? _cat == null
                                        : _cat == category,
                                    activeColor: NX.blue,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    side: const BorderSide(
                                        color: Color(0xFFCBD5E1), width: 1.5),
                                    onChanged: (_) =>
                                        setState(() => _cat = category),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    category == null
                                        ? 'Todas las categorías'
                                        : store.categoriaNombre(category),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ]),
                            ),
                        ],
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: filterFillColor,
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
                                _cat == null
                                    ? 'Todas las categorías'
                                    : store.categoriaNombre(_cat!),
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
                      width: 130,
                      child: PopupMenuButton<String>(
                        tooltip: 'Filtrar por estado',
                        offset: const Offset(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 12,
                        padding: EdgeInsets.zero,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF11162B)
                            : NX.surface,
                        onSelected: (value) => setState(() => _estado = value),
                        itemBuilder: (_) => [
                          for (final state in const [
                            'Todos',
                            'Activo',
                            'Inactivo'
                          ])
                            PopupMenuItem<String>(
                              value: state,
                              height: 48,
                              child: Row(children: [
                                Icon(
                                  state == 'Todos'
                                      ? Icons.label_outline
                                      : state == 'Activo'
                                          ? Icons.check_circle
                                          : Icons.remove_circle,
                                  size: 21,
                                  color: state == 'Todos'
                                      ? NX.purple
                                      : state == 'Activo'
                                          ? NX.ok
                                          : NX.muted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    state,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ]),
                            ),
                        ],
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: filterFillColor,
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
                ]),
              ),
              Expanded(
                child: _ProductCatalogueGrid(
                  items: items,
                  onRefresh: () => refrescarDatos(context),
                  onOpen: (p) => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProductoDetalleScreen(p)),
                  ),
                  onEdit: (p) => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ProductoFormScreen(producto: p)),
                  ),
                  onToggle: _toggle,
                ),
              ),
            ]),
          );
        },
      );
}

class _ProductCatalogueGrid extends StatefulWidget {
  final List<Producto> items;
  final Future<void> Function() onRefresh;
  final ValueChanged<Producto> onOpen;
  final ValueChanged<Producto> onEdit;
  final Future<void> Function(Producto) onToggle;

  const _ProductCatalogueGrid({
    required this.items,
    required this.onRefresh,
    required this.onOpen,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  State<_ProductCatalogueGrid> createState() => _ProductCatalogueGridState();
}

class _ProductCatalogueGridState extends State<_ProductCatalogueGrid> {
  int _limit = 10;

  @override
  void didUpdateWidget(covariant _ProductCatalogueGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) _limit = 10;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(
              height: 260,
              child:
                  EmptyState('No se encontraron productos con ese criterio.'),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 650 ? 3 : 2;
        final itemWidth =
            (constraints.maxWidth - 28 - (columns - 1) * 12) / columns;
        final artworkHeight = (itemWidth * .72).clamp(100.0, 130.0).toDouble();
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.extentAfter < 240 &&
                _limit < widget.items.length) {
              setState(() =>
                  _limit = (_limit + 10).clamp(0, widget.items.length).toInt());
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: artworkHeight + 100,
              ),
              itemCount: widget.items.take(_limit).length,
              itemBuilder: (context, index) {
                final product = widget.items[index];
                return _ProductCard(
                  product: product,
                  category: store.categoriaNombre(product.idCategoria),
                  artworkHeight: artworkHeight,
                  onTap: () => widget.onOpen(product),
                  onEdit: () => widget.onEdit(product),
                  onToggle: () => widget.onToggle(product),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  final Producto product;
  final String category;
  final double artworkHeight;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  const _ProductCard({
    required this.product,
    required this.category,
    required this.artworkHeight,
    required this.onTap,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = Theme.of(context).cardColor;
    final stockColor =
        product.activo && product.stockBajo ? NX.danger : NX.muted;
    return Container(
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        gradient: NX.authGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: (isDark ? NX.blue : NX.purple).withAlpha(22),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(21),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                Hero(
                  tag: 'product-art-${product.id}',
                  child: SizedBox(
                    height: artworkHeight,
                    width: double.infinity,
                    child: _ProductArtwork(
                      product: product,
                      isDark: isDark,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 105),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: (isDark ? NX.navy : Colors.white).withAlpha(225),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? NX.cyan : NX.blue,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Column(children: [
                    _ProductActionButton(
                      icon: Icons.edit_outlined,
                      tooltip: 'Editar',
                      onPressed: onEdit,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 5),
                    _ProductActionButton(
                      icon: product.activo
                          ? Icons.toggle_on
                          : Icons.toggle_off_outlined,
                      tooltip: product.activo ? 'Inactivar' : 'Activar',
                      onPressed: onToggle,
                      isDark: isDark,
                      color: product.activo ? NX.ok : NX.muted,
                    ),
                  ]),
                ),
              ]),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.nombre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 12.5,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        money(product.precioVenta),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: NX.cyan,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(children: [
                        Icon(Icons.inventory_2_outlined,
                            size: 13, color: stockColor),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Stock ${product.existencias}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: stockColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          product.activo
                              ? Icons.check_circle
                              : Icons.remove_circle_outline,
                          size: 13,
                          color: product.activo ? NX.ok : NX.muted,
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool isDark;
  final Color? color;

  const _ProductActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.isDark,
    this.color,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: (isDark ? NX.navy : Colors.white).withAlpha(220),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: 19, color: color ?? NX.blue),
        ),
      );
}

class _ProductArtwork extends StatelessWidget {
  final Producto product;
  final bool isDark;
  final BoxFit fit;

  const _ProductArtwork({
    required this.product,
    required this.isDark,
    required this.fit,
  });

  IconData get _icon => switch (product.idCategoria) {
        1 => Icons.mouse_outlined,
        2 => Icons.headphones_outlined,
        3 => Icons.storage_rounded,
        4 => Icons.router_outlined,
        5 => Icons.monitor_outlined,
        _ => Icons.cable_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final background = isDark
        ? const [Color(0xFF08142F), Color(0xFF171044)]
        : const [Color(0xFFF0FAFF), Color(0xFFF4EDFF)];
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: background,
            ),
          ),
        ),
        if (product.fotoBytes != null)
          Image.memory(product.fotoBytes!, fit: fit)
        else if (product.fotoUrl != null)
          FotoServidor(product.fotoUrl!,
              fit: fit,
              alFallar: Center(
                  child: Icon(_icon,
                      size: 60, color: isDark ? NX.cyan : NX.blue)))
        else if (product.fotoAsset != null)
          Image.asset(product.fotoAsset!, fit: fit)
        else ...[
          Positioned(
            top: -34,
            right: -24,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NX.cyan.withAlpha(isDark ? 35 : 22),
              ),
            ),
          ),
          Center(
            child: Icon(
              _icon,
              size: 68,
              color: isDark ? NX.cyan : NX.blue.withAlpha(190),
              shadows: [
                Shadow(
                  color: NX.purple.withAlpha(isDark ? 150 : 70),
                  blurRadius: 26,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════ REGISTRAR / EDITAR PRODUCTO (HU_M06, HU_M12) ═══════════════════════

class ProductoFormScreen extends StatefulWidget {
  final Producto? producto;
  final String? codigoInicial;
  const ProductoFormScreen({super.key, this.producto, this.codigoInicial});
  @override
  State<ProductoFormScreen> createState() => _ProductoFormScreenState();
}

class _ProductoFormScreenState extends State<ProductoFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _codigo = TextEditingController(
      text: widget.producto?.codigoBarras ?? widget.codigoInicial ?? '');
  late final _nombre =
      TextEditingController(text: widget.producto?.nombre ?? '');
  late final _desc =
      TextEditingController(text: widget.producto?.descripcion ?? '');
  late final _min =
      TextEditingController(text: widget.producto?.stockMin.toString() ?? '');
  late final _max =
      TextEditingController(text: widget.producto?.stockMax.toString() ?? '');
  late final _exist = TextEditingController(
      text: widget.producto?.existencias.toString() ?? '');
  late final _pc = TextEditingController(
      text: widget.producto?.precioCompra.round().toString() ?? '');
  late final _pv = TextEditingController(
      text: widget.producto?.precioVenta.round().toString() ?? '');
  late int? _cat = widget.producto?.idCategoria;
  late bool _foto = widget.producto?.tieneFoto ?? false;
  ArchivoLocal? _fotoNueva;

  bool get _edit => widget.producto != null;

  Future<void> _escanear() async {
    final code = await scanBarcode(context);
    if (code != null) setState(() => _codigo.text = code); // CA_M07_05
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final cat = _cat!;
    final min = int.parse(_min.text);
    final max = int.parse(_max.text);
    final ex = int.parse(_exist.text);
    final pc = double.parse(_pc.text);
    final pv = double.parse(_pv.text);
    final ok = _edit
        ? await guardar(
            context,
            () => store.editarProducto(widget.producto!,
                idCategoria: cat,
                codigo: _codigo.text,
                nombre: _nombre.text,
                descripcion: _desc.text,
                min: min,
                max: max,
                existencias: ex,
                pc: pc,
                pv: pv,
                foto: _fotoNueva),
            exito: 'Producto actualizado correctamente.')
        : await guardar(
            context,
            () => store.agregarProducto(
                idCategoria: cat,
                codigo: _codigo.text,
                nombre: _nombre.text,
                descripcion: _desc.text,
                min: min,
                max: max,
                existencias: ex,
                pc: pc,
                pv: pv,
                foto: _fotoNueva),
            exito: 'Producto registrado con estado Activo.');
    if (ok && mounted) Navigator.pop(context);
  }

  String? _num(String? v) {
    if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(_edit ? 'Editar producto' : 'Registrar producto')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            NxDropdown<int>(
              label: 'Categoría',
              value: _cat,
              hint: 'Selecciona una categoría',
              items: store.categorias
                  .map((c) =>
                      DropdownMenuItem(value: c.id, child: Text(c.nombre)))
                  .toList(),
              onChanged: (v) => setState(() => _cat = v),
              validator: (v) => v == null ? 'Selecciona una categoría' : null,
            ),
            NxField(
              label: 'Código de barras',
              controller: _codigo,
              keyboard: TextInputType.number,
              formatters: [onlyDigits],
              suffix: IconButton(
                  icon: const Icon(Icons.qr_code_scanner, color: NX.blue),
                  onPressed: _escanear),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
                if (store.codigoExiste(v, exceptoId: widget.producto?.id))
                  return 'Ya existe un producto con este código';
                return null;
              },
            ),
            NxField(
                label: 'Nombre',
                controller: _nombre,
                validator: (v) => reqd(v)),
            NxField(
                label: 'Descripción',
                controller: _desc,
                maxLines: 3,
                validator: (v) => reqd(v)),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: NxField(
                      label: 'Stock mín.',
                      controller: _min,
                      keyboard: TextInputType.number,
                      formatters: [onlyDigits],
                      validator: _num)),
              const SizedBox(width: 10),
              Expanded(
                child: NxField(
                  label: 'Stock máx.',
                  controller: _max,
                  keyboard: TextInputType.number,
                  formatters: [onlyDigits],
                  validator: (v) {
                    final e = _num(v);
                    if (e != null) return e;
                    final mn = int.tryParse(_min.text);
                    if (mn != null && mn >= int.parse(v!))
                      return 'Debe ser mayor al mínimo';
                    return null;
                  },
                ),
              ),
            ]),
            NxField(
                label: _edit ? 'Existencias (un cambio queda como ajuste)' : 'Existencias iniciales',
                controller: _exist,
                keyboard: TextInputType.number,
                formatters: [onlyDigits],
                validator: _num),
            NxField(
                label: 'Precio de compra',
                controller: _pc,
                keyboard: TextInputType.number,
                formatters: [onlyDigits],
                validator: _num),
            NxField(
              label: 'Precio de venta',
              controller: _pv,
              keyboard: TextInputType.number,
              formatters: [onlyDigits],
              validator: (v) {
                final e = _num(v);
                if (e != null) return e;
                final pc = double.tryParse(_pc.text);
                if (pc != null && double.parse(v!) <= pc)
                  return 'Debe ser mayor al precio de compra';
                return null;
              },
            ),
            FotoProductoField(
                tieneFoto: _foto,
                fotoBytes: _fotoNueva?.bytes,
                fotoUrl: widget.producto?.fotoUrl,
                onChanged: (archivo) => setState(() {
                      _fotoNueva = archivo;
                      _foto = true;
                    })),
            GradientButton(
                label: _edit ? 'Guardar cambios' : 'Registrar',
                onPressed: _guardar),
          ]),
        ),
      );
}

// ═══════════════════════ DETALLE DE PRODUCTO (HU_M11) ═══════════════════════

class ProductoDetalleScreen extends StatelessWidget {
  final Producto producto;
  const ProductoDetalleScreen(this.producto, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final p = store.productoPorId(producto.id) ?? producto;
          final nivel = p.existencias <= p.stockMin
              ? ('Nivel de stock mínimo', NX.danger)
              : p.existencias >= p.stockMax
                  ? ('Nivel de stock máximo', NX.warn)
                  : ('Nivel de stock normal', NX.ok);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Producto'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ProductoFormScreen(producto: p))),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                Container(
                  padding: const EdgeInsets.all(1.4),
                  decoration: BoxDecoration(
                    gradient: NX.authGradient,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: NX.blue.withAlpha(35),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: Hero(
                      tag: 'product-art-${p.id}',
                      child: SizedBox(
                        height: 280,
                        width: double.infinity,
                        child: _ProductArtwork(
                          product: p,
                          isDark:
                              Theme.of(context).brightness == Brightness.dark,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: Text(
                      store.categoriaNombre(p.idCategoria).toUpperCase(),
                      style: const TextStyle(
                        color: NX.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                  EstadoChip(p.estado),
                ]),
                const SizedBox(height: 6),
                Text(
                  p.nombre,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 25,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  money(p.precioVenta),
                  style: const TextStyle(
                    color: NX.cyan,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                NxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.inventory_2_outlined,
                            color: nivel.$2, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            nivel.$1,
                            style: TextStyle(
                              color: nivel.$2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${p.existencias} unidades',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: p.stockMax <= 0
                            ? 0
                            : (p.existencias / p.stockMax)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                        minHeight: 7,
                        backgroundColor: NX.field,
                        color: nivel.$2,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Mínimo ${p.stockMin} · Máximo ${p.stockMax}',
                        style: const TextStyle(color: NX.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (p.descripcion.isNotEmpty) ...[
                  const SectionTitle('Descripción'),
                  NxCard(
                    child: Text(
                      p.descripcion,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
                const SectionTitle('Información del producto'),
                NxCard(
                  child: Column(children: [
                    KeyValue('Código de barras', p.codigoBarras),
                    KeyValue('Precio de compra', money(p.precioCompra)),
                    KeyValue('Precio de venta', money(p.precioVenta)),
                    KeyValue(
                        'Stock mín. / máx.', '${p.stockMin} / ${p.stockMax}'),
                  ]),
                ),
                const SectionTitle('Movimientos de inventario'),
                if (p.movimientos.isEmpty)
                  const NxCard(
                    child: Text('Sin movimientos registrados.',
                        style: TextStyle(color: NX.muted)),
                  )
                else
                  ...p.movimientos.take(12).map((m) {
                    final entrada = m.cantidad > 0 && m.tipo != 'Salida';
                    final c = m.tipo == 'Salida'
                        ? NX.danger
                        : (m.tipo == 'Ajuste' ? NX.warn : NX.ok);
                    return NxCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(children: [
                        Icon(
                          m.tipo == 'Salida'
                              ? Icons.south_east
                              : (entrada ? Icons.north_east : Icons.tune),
                          color: c,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.detalle,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13)),
                              Text('${m.tipo} · ${fdate(m.fecha)}',
                                  style: const TextStyle(
                                      color: NX.muted, fontSize: 11.5)),
                            ],
                          ),
                        ),
                        Text(
                          '${m.tipo == 'Salida' ? '-' : (m.cantidad > 0 ? '+' : '')}${m.cantidad}',
                          style:
                              TextStyle(color: c, fontWeight: FontWeight.w800),
                        ),
                      ]),
                    );
                  }),
              ],
            ),
            bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: GradientButton(
                label: 'Editar producto',
                icon: Icons.edit_outlined,
                borderRadius: 28,
                height: 54,
                gradient: NX.authGradient,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ProductoFormScreen(producto: p)),
                ),
              ),
            ),
          );
        },
      );
}

/// Foto guardada en el servidor. Las del catálogo inicial (/Products/...) vienen
/// incluidas en la app, así se ven al instante y sin datos móviles.
class FotoServidor extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final Widget alFallar;
  const FotoServidor(this.url,
      {super.key, required this.fit, required this.alFallar});

  @override
  Widget build(BuildContext context) {
    Widget red() => Image.network(Api.url(url),
        fit: fit, errorBuilder: (_, __, ___) => alFallar);
    if (!url.startsWith('/Products/')) return red();
    final archivo = Uri.decodeComponent(url.substring('/Products/'.length));
    return Image.asset('public/Products/$archivo',
        fit: fit, errorBuilder: (_, __, ___) => red());
  }
}
