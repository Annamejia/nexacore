import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'reportes.dart';
import 'shell.dart';

/// Dashboard / Inicio (HU_M38 – HU_M41).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _dias = 0;
  int? _cat;
  String _reporte = 'Ventas';
  bool _comparacionSemanal = false;
  static const _legacyMetricKeys = [
    'pedidos30',
    'pedidosActivos',
    'productosDisponibles',
    'stockBajo',
  ];
  static const _metricOptions = <({String key, String label, IconData icon})>[
    (
      key: 'pedidos30',
      label: 'Pedidos registrados · 30 días',
      icon: Icons.shopping_bag_outlined
    ),
    (
      key: 'pedidosActivos',
      label: 'Pedidos activos',
      icon: Icons.local_shipping_outlined
    ),
    (
      key: 'productosDisponibles',
      label: 'Productos disponibles',
      icon: Icons.inventory_2_outlined
    ),
    (
      key: 'stockBajo',
      label: 'Productos con stock bajo',
      icon: Icons.warning_amber_rounded
    ),
    (
      key: 'ventasCompras',
      label: 'Ventas vs. compras',
      icon: Icons.compare_arrows
    ),
    (
      key: 'alertasStock',
      label: 'Detalle de alertas de stock',
      icon: Icons.notifications_active_outlined
    ),
    (
      key: 'topProductos',
      label: 'Top productos del mes',
      icon: Icons.trending_up
    ),
    (
      key: 'estadosPedidos',
      label: 'Estado de pedidos',
      icon: Icons.assignment_outlined
    ),
    (
      key: 'ultimosPedidos',
      label: 'Últimos pedidos',
      icon: Icons.receipt_long_outlined
    ),
    (
      key: 'pagos',
      label: 'Ventas por método de pago',
      icon: Icons.pie_chart_outline
    ),
    (
      key: 'rentabilidad',
      label: 'Análisis de rentabilidad',
      icon: Icons.account_balance_outlined
    ),
    (key: 'reportes', label: 'Reportes', icon: Icons.assessment_outlined),
  ];
  static final _metricKeys =
      _metricOptions.map((option) => option.key).toList();
  Set<String> _visibleMetrics = _metricKeys.toSet();

  @override
  void initState() {
    super.initState();
    _loadMetricPreferences();
  }

  Future<void> _loadMetricPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('dashboard_metrics');
    if (!mounted || stored == null) return;
    final metrics = stored.toSet()..retainAll(_metricKeys);
    if (prefs.getInt('dashboard_metrics_version') != 2) {
      metrics.addAll(
        _metricKeys.where((key) => !_legacyMetricKeys.contains(key)),
      );
      await prefs.setStringList('dashboard_metrics', metrics.toList());
      await prefs.setInt('dashboard_metrics_version', 2);
    }
    if (!mounted) return;
    setState(() => _visibleMetrics = metrics);
  }

  Future<void> _saveMetricPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('dashboard_metrics', _visibleMetrics.toList());
    await prefs.setInt('dashboard_metrics_version', 2);
  }

  Future<void> _openMetricFilter() async {
    final draft = Set<String>.from(_visibleMetrics);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Personalizar métricas',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: _metricOptions
                          .map((option) => CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: draft.contains(option.key),
                                title: Text(option.label),
                                secondary: Icon(option.icon),
                                onChanged: (value) => setSheetState(
                                  () => value == true
                                      ? draft.add(option.key)
                                      : draft.remove(option.key),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheetState(
                          () => draft
                            ..clear()
                            ..addAll(_metricKeys),
                        ),
                        child: const Text('Restaurar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          setState(() => _visibleMetrics = draft);
                          _saveMetricPreferences();
                          Navigator.pop(context);
                        },
                        child: const Text('Aplicar'),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final nombre =
              (store.sesion?.nombre ?? 'Administrador').split(' ').first;
          final serie = _comparacionSemanal
              ? store.ventasComprasSemana()
              : store.ventasComprasSeisMeses();
          final ventasComparacion =
              serie.fold<double>(0, (total, e) => total + e.value.valor);
          final comprasComparacion =
              serie.fold<double>(0, (total, e) => total + e.value.costo);
          final top = (_dias == 0
                  ? store.masVendidosMes(categoria: _cat)
                  : store.masVendidos(_dias, categoria: _cat))
              .take(5)
              .toList();
          final alertas = store.alertasStock;
          final stockBajo = store.productosStockBajo;
          final estados = store.resumenPedidos30Dias;
          final pagos = store.ventasPorMetodoPago30Dias;
          final pagosTotal =
              pagos.fold<double>(0, (total, e) => total + e.value.valor);
          final rentabilidad = store.rentabilidadPorCategoria30Dias;
          final reportData = switch (_reporte) {
            'Compras' => store.comprasPorProveedor90Dias,
            'Por categoría' => store.productosPorCategoria90Dias,
            _ => store.ventasPorMunicipio90Dias,
          };
          return Scaffold(
            appBar: AppBar(
              title: const Text('Inicio'),
              actions: [
                IconButton(
                  tooltip: 'Personalizar métricas',
                  icon: const Icon(Icons.tune),
                  onPressed: _openMetricFilter,
                ),
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeModeNotifier,
                  builder: (context, mode, _) => IconButton(
                    tooltip:
                        mode == ThemeMode.dark ? 'Modo claro' : 'Modo oscuro',
                    icon: Icon(mode == ThemeMode.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined),
                    onPressed: () => themeModeNotifier.value =
                        mode == ThemeMode.dark
                            ? ThemeMode.light
                            : ThemeMode.dark,
                  ),
                ),
                IconButton(
                  tooltip: 'Reportes',
                  icon: const Icon(Icons.bar_chart_rounded),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ReportesScreen())),
                ),
              ],
            ),
            body: RefreshIndicator(
              onRefresh: () async {
                try {
                  await store.recargar();
                } catch (e) {
                  if (context.mounted) snack(context, '$e', error: true);
                }
              },
              child: ListView(padding: const EdgeInsets.all(16), children: [
                // Resumen del día
                Container(
                  height: 206,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: NX.heroGradient,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: NX.blue.withAlpha(
                          Theme.of(context).brightness == Brightness.dark
                              ? 25
                              : 55,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Stack(children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hola, $nombre',
                            style: const TextStyle(
                                color: Color(0xFFA7B4DD), fontSize: 13)),
                        const SizedBox(height: 6),
                        const Text('VENTAS DEL MES',
                            style: TextStyle(
                                color: NX.cyan,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4)),
                        const SizedBox(height: 4),
                        Text(money(store.ventasMes),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Icon(
                              store.variacionVentasMes >= 0
                                  ? Icons.trending_up
                                  : Icons.trending_down,
                              color: store.variacionVentasMes >= 0
                                  ? NX.cyan
                                  : const Color(0xFFFF8A9B),
                              size: 17),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${store.variacionVentasMes >= 0 ? '+' : ''}${store.variacionVentasMes.toStringAsFixed(1)}% frente al mes anterior',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFFA7B4DD), fontSize: 12.5),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Text(
                          '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} · Valores sin IVA',
                          style: const TextStyle(
                              color: Color(0xFFA7B4DD), fontSize: 11),
                        ),
                      ],
                    ),
                    if (Theme.of(context).brightness == Brightness.light)
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: _HeroBars(),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (_visibleMetrics.isNotEmpty)
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (_visibleMetrics.contains('pedidos30'))
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 44) / 2,
                          child: _Kpi(
                            icon: Icons.shopping_bag_outlined,
                            color: NX.purple,
                            value: '${store.pedidosRegistrados30Dias}',
                            label: 'Pedidos registrados · 30 días',
                            onTap: () => tabNotifier.value = 3,
                          ),
                        ),
                      if (_visibleMetrics.contains('pedidosActivos'))
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 44) / 2,
                          child: _Kpi(
                            icon: Icons.local_shipping_outlined,
                            color: NX.blue,
                            value: '${store.pedidosActivos}',
                            label: 'Pedidos activos',
                            onTap: () => tabNotifier.value = 3,
                          ),
                        ),
                      if (_visibleMetrics.contains('productosDisponibles'))
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 44) / 2,
                          child: _Kpi(
                            icon: Icons.inventory_2_outlined,
                            color: NX.sky,
                            value: '${store.productosDisponibles}',
                            label: 'Productos disponibles',
                            onTap: () => tabNotifier.value = 2,
                          ),
                        ),
                      if (_visibleMetrics.contains('stockBajo'))
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width - 44) / 2,
                          child: _Kpi(
                            icon: Icons.warning_amber_rounded,
                            color: NX.danger,
                            value: '${stockBajo.length}',
                            label: 'Productos con stock bajo',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const AlertasScreen()),
                            ),
                          ),
                        ),
                    ],
                  ),

                if (_visibleMetrics.contains('ventasCompras')) ...[
                  SectionTitle(_comparacionSemanal
                      ? 'Ventas vs. compras · esta semana'
                      : 'Ventas vs. compras · últimos 6 meses'),
                  NxCard(
                    child: Column(children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Semanal'),
                              selected: _comparacionSemanal,
                              onSelected: (_) =>
                                  setState(() => _comparacionSemanal = true),
                            ),
                            ChoiceChip(
                              label: const Text('Mensual'),
                              selected: !_comparacionSemanal,
                              onSelected: (_) =>
                                  setState(() => _comparacionSemanal = false),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: _ComparisonTotal(
                            label: 'VENTAS',
                            value: ventasComparacion,
                            color: NX.blue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ComparisonTotal(
                            label: 'COMPRAS',
                            value: comprasComparacion,
                            color: NX.purple,
                          ),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Balance del periodo: ${money(ventasComparacion - comprasComparacion)}',
                          style: const TextStyle(
                            color: NX.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _Leyenda(color: NX.blue, label: 'Ventas'),
                          SizedBox(width: 14),
                          _Leyenda(color: NX.purple, label: 'Compras'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 190,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _ComparisonBarPainter(
                            serie,
                            labelColor:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ventas: pedidos en proceso o entregados. Compras: excepto anuladas.',
                        style: TextStyle(color: NX.muted, fontSize: 11),
                      ),
                    ]),
                  ),
                ],

                if (_visibleMetrics.contains('alertasStock')) ...[
                  SectionTitle('Stock bajo',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const AlertasScreen())),
                        child: const Text('Ver todas'),
                      )),
                  if (alertas.isEmpty)
                    const NxCard(
                        child: Text('Sin alertas activas. ¡Todo en orden!',
                            style: TextStyle(color: NX.muted)))
                  else
                    ...alertas.take(3).map((p) => _AlertaTile(p)),
                ],

                if (_visibleMetrics.contains('topProductos')) ...[
                  SectionTitle('Top productos del mes'),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _dias,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8)),
                        items: const [
                          DropdownMenuItem(
                              value: 0, child: Text('Mes en curso')),
                          DropdownMenuItem(
                              value: 7, child: Text('Últimos 7 días')),
                          DropdownMenuItem(
                              value: 30, child: Text('Últimos 30 días'))
                        ],
                        onChanged: (v) => setState(() => _dias = v!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        value: _cat,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8)),
                        items: [
                          const DropdownMenuItem<int?>(
                              value: null, child: Text('Todas las categorías')),
                          ...store.categorias.map((c) => DropdownMenuItem<int?>(
                              value: c.id, child: Text(c.nombre))),
                        ],
                        onChanged: (v) => setState(() => _cat = v),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  if (top.isEmpty)
                    const NxCard(
                        child: Text('Sin ventas en el periodo seleccionado.',
                            style: TextStyle(color: NX.muted)))
                  else
                    ...List.generate(top.length, (i) {
                      final e = top[i];
                      final maxQ = top.first.value;
                      return NxCard(
                        child: Row(children: [
                          CircleAvatar(
                              radius: 14,
                              backgroundColor: NX.pill,
                              child: Text('${i + 1}',
                                  style: const TextStyle(
                                      color: NX.blue,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.key.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5)),
                                  if (_dias == 0)
                                    Text(
                                        'Ingresos ${money(store.ingresosProductoMes(e.key))}  ·  Stock ${e.key.existencias}',
                                        style: const TextStyle(
                                            color: NX.muted, fontSize: 11)),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                        value: e.value / maxQ,
                                        minHeight: 6,
                                        backgroundColor: NX.field,
                                        color: NX.blue),
                                  ),
                                ]),
                          ),
                          const SizedBox(width: 12),
                          Text('${e.value} u.',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      );
                    }),
                ],
                if (_visibleMetrics.contains('estadosPedidos')) ...[
                  const SizedBox(height: 10),
                  SectionTitle('Estado de pedidos · últimos 30 días'),
                  NxCard(
                    child: Column(
                      children: estados
                          .map((e) => _EstadoPedidoRow(
                                estado: e.key,
                                metric: e.value,
                                total: estados.fold<int>(0,
                                    (sum, item) => sum + item.value.cantidad),
                              ))
                          .toList(),
                    ),
                  ),
                ],
                if (_visibleMetrics.contains('ultimosPedidos')) ...[
                  SectionTitle('Últimos pedidos',
                      trailing: TextButton(
                        onPressed: () => tabNotifier.value = 3,
                        child: const Text('Ver todos'),
                      )),
                  if (store.ventas.isEmpty)
                    const NxCard(
                      child: Text('Aún no hay pedidos registrados.',
                          style: TextStyle(color: NX.muted)),
                    )
                  else
                    ...store.ventas.take(5).map((v) => NxCard(
                          onTap: () => tabNotifier.value = 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    'Pedido #${v.id} · ${v.cliente.nombre}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                                EstadoChip(v.estado),
                              ]),
                              const SizedBox(height: 6),
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    fdate(v.fechaPedido),
                                    style: const TextStyle(
                                        color: NX.muted, fontSize: 12),
                                  ),
                                ),
                                Text(money(v.subtotal),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                              ]),
                            ],
                          ),
                        )),
                ],
                if (_visibleMetrics.contains('pagos')) ...[
                  SectionTitle('Ventas por método de pago · últimos 30 días'),
                  NxCard(
                    child: Column(children: [
                      SizedBox(
                        width: 116,
                        height: 116,
                        child: CustomPaint(
                          painter: _PaymentRingPainter(pagos),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(money(pagosTotal),
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800)),
                                const Text('ventas',
                                    style: TextStyle(
                                        color: NX.muted, fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...pagos.map((e) => _PagoRow(
                            metodo: e.key,
                            metric: e.value,
                            total: pagosTotal,
                          )),
                    ]),
                  ),
                ],
                if (_visibleMetrics.contains('rentabilidad')) ...[
                  SectionTitle('Análisis de rentabilidad · últimos 30 días'),
                  NxCard(
                    child: rentabilidad.isEmpty
                        ? const Text('Sin ventas para calcular rentabilidad.',
                            style: TextStyle(color: NX.muted))
                        : Column(
                            children: rentabilidad
                                .map((e) => _RentabilidadRow(
                                    categoria: e.key, metric: e.value))
                                .toList(),
                          ),
                  ),
                ],
                if (_visibleMetrics.contains('reportes')) ...[
                  SectionTitle('Reportes'),
                  NxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ventas, compras y unidades por categoría · últimos 90 días',
                          style: TextStyle(color: NX.muted, fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: ['Ventas', 'Compras', 'Por categoría']
                              .map((tipo) => ChoiceChip(
                                    label: Text(tipo),
                                    selected: _reporte == tipo,
                                    onSelected: (_) =>
                                        setState(() => _reporte = tipo),
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          switch (_reporte) {
                            'Compras' =>
                              'Concentración de compras por proveedor',
                            'Por categoría' =>
                              'Unidades vendidas por categoría',
                            _ => 'Ventas por municipio',
                          },
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        if (reportData.isEmpty ||
                            reportData.every((e) =>
                                e.value.cantidad == 0 && e.value.valor == 0))
                          const Text('Sin datos en el periodo.',
                              style: TextStyle(color: NX.muted))
                        else
                          ...reportData
                              .where((e) =>
                                  e.value.cantidad > 0 || e.value.valor > 0)
                              .take(6)
                              .map((e) => _ReporteBar(
                                    label: e.key,
                                    metric: e.value,
                                    maxValue:
                                        reportData.fold<double>(0, (max, row) {
                                      final value = _reporte == 'Por categoría'
                                          ? row.value.cantidad.toDouble()
                                          : row.value.valor;
                                      return value > max ? value : max;
                                    }),
                                    porUnidades: _reporte == 'Por categoría',
                                  )),
                      ],
                    ),
                  ),
                ],
                NxCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline, color: NX.blue),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cómo se calcula',
                                style: TextStyle(
                                    color: NX.blue,
                                    fontWeight: FontWeight.w800)),
                            SizedBox(height: 6),
                            Text(
                              'Las ventas incluyen pedidos en proceso o entregados; pendientes y cancelados no suman. Ventas y compras se calculan como cantidad × precio unitario, sin IVA. Las compras anuladas se excluyen. Los periodos usan la fecha actual y el stock bajo considera productos activos.',
                              style: TextStyle(color: NX.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ReportesScreen())),
                  icon: const Icon(Icons.assessment_outlined),
                  label: const Text('Abrir reportes detallados'),
                ),
              ]),
            ),
          );
        },
      );
}

class _HeroBars extends StatelessWidget {
  const _HeroBars();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 118,
        height: 112,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              width: 30,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(90),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 30,
              height: 82,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(115),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 30,
              height: 108,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(150),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
          ],
        ),
      );
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback onTap;
  const _Kpi(
      {required this.icon,
      required this.color,
      required this.value,
      required this.label,
      required this.onTap});
  @override
  Widget build(BuildContext context) => NxCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 10),
          Text(value,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface)),
          Text(label, style: const TextStyle(color: NX.muted, fontSize: 12)),
        ]),
      );
}

class _AlertaTile extends StatelessWidget {
  final Producto p;
  const _AlertaTile(this.p);
  @override
  Widget build(BuildContext context) => NxCard(
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: NX.danger),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nombre,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text('Quedan ${p.existencias} · mínimo ${p.stockMin}',
                  style: const TextStyle(
                      color: NX.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
          TextButton(
              onPressed: () => store.marcarAlertaAtendida(p),
              child: const Text('Atendida')),
        ]),
      );
}

/// Listado completo de alertas activas (CA_M40_02).
class AlertasScreen extends StatelessWidget {
  const AlertasScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final l = store.alertasStock;
          return Scaffold(
            appBar: AppBar(title: const Text('Alertas de stock bajo')),
            body: l.isEmpty
                ? const EmptyState('No hay alertas activas.',
                    icon: Icons.check_circle_outline)
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: l.map((p) => _AlertaTile(p)).toList()),
          );
        },
      );
}

class _Leyenda extends StatelessWidget {
  final Color color;
  final String label;
  const _Leyenda({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(color: NX.muted, fontSize: 11)),
        ],
      );
}

class _ComparisonTotal extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _ComparisonTotal({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                  color: color, fontSize: 10, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              money(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w800),
            ),
          ],
        ),
      );
}

class _ComparisonBarPainter extends CustomPainter {
  final List<MapEntry<String, DashboardMetric>> data;
  final Color labelColor;

  _ComparisonBarPainter(this.data, {required this.labelColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty || size.width <= 0 || size.height <= 24) return;
    final maxValue = data.fold<double>(0, (max, e) {
      final value =
          e.value.valor > e.value.costo ? e.value.valor : e.value.costo;
      return value > max ? value : max;
    });
    final slot = size.width / data.length;
    final barWidth = (slot * .26).clamp(4.0, 14.0).toDouble();
    final chartHeight = size.height - 24;
    canvas.drawLine(
      Offset(0, chartHeight),
      Offset(size.width, chartHeight),
      Paint()
        ..color = NX.border
        ..strokeWidth = 1,
    );
    for (var i = 0; i < data.length; i++) {
      final center = slot * (i + .5);
      final entry = data[i];
      for (final series in [
        (entry.value.valor, NX.blue, -barWidth / 2),
        (entry.value.costo, NX.purple, barWidth / 2),
      ]) {
        final height = maxValue == 0
            ? 0.0
            : (series.$1 / maxValue * (chartHeight - 14))
                .clamp(0.0, chartHeight)
                .toDouble();
        if (height > 0) {
          final rect = RRect.fromRectAndCorners(
            Rect.fromLTWH(center + series.$3 - barWidth / 2,
                chartHeight - height, barWidth, height),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5),
          );
          canvas.drawRRect(rect, Paint()..color = series.$2);
        }
      }
      _paintText(
          canvas, entry.key, Offset(center, chartHeight + 5), 10, labelColor);
    }
  }

  @override
  bool shouldRepaint(covariant _ComparisonBarPainter old) =>
      old.data != data || old.labelColor != labelColor;
}

class _EstadoPedidoRow extends StatelessWidget {
  final String estado;
  final DashboardMetric metric;
  final int total;
  const _EstadoPedidoRow({
    required this.estado,
    required this.metric,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : metric.cantidad / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text(estado,
                style: TextStyle(
                    color: EstadoChip.colorOf(estado),
                    fontWeight: FontWeight.w700)),
          ),
          Text('${metric.cantidad}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 12),
          SizedBox(
            width: 52,
            child: Text('${(share * 100).toStringAsFixed(0)}%',
                textAlign: TextAlign.end,
                style: const TextStyle(color: NX.muted, fontSize: 11)),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 88,
            child: Text(money(metric.valor),
                textAlign: TextAlign.end,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: share,
          minHeight: 4,
          backgroundColor: NX.field,
          color: EstadoChip.colorOf(estado),
        ),
      ]),
    );
  }
}

class _PaymentRingPainter extends CustomPainter {
  final List<MapEntry<String, DashboardMetric>> data;
  _PaymentRingPainter(this.data);

  static const _colors = [NX.blue, NX.purple, NX.sky];

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final total = data.fold<double>(0, (sum, e) => sum + e.value.valor);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total == 0) {
      canvas.drawArc(rect, -1.5708, 6.2832, false, paint..color = NX.border);
      return;
    }
    var start = -1.5708;
    for (var i = 0; i < data.length; i++) {
      final sweep = data[i].value.valor / total * 6.2832;
      if (sweep > 0) {
        canvas.drawArc(rect, start, sweep, false,
            paint..color = _colors[i % _colors.length]);
        start += sweep;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaymentRingPainter old) => old.data != data;
}

class _PagoRow extends StatelessWidget {
  final String metodo;
  final DashboardMetric metric;
  final double total;
  const _PagoRow(
      {required this.metodo, required this.metric, required this.total});

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : metric.valor / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(metodo,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(
              '${metric.cantidad} ventas · ${(share * 100).toStringAsFixed(0)}%',
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: Text(money(metric.valor),
              style: const TextStyle(color: NX.muted, fontSize: 11)),
        ),
      ]),
    );
  }
}

class _RentabilidadRow extends StatelessWidget {
  final String categoria;
  final DashboardMetric metric;
  const _RentabilidadRow({required this.categoria, required this.metric});

  @override
  Widget build(BuildContext context) {
    final progreso = (metric.margenPorcentaje / 100).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(categoria,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
          Text('${metric.margenPorcentaje.toStringAsFixed(1)}%',
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        Text(
          'Ingresos ${money(metric.valor)} · Margen ${money(metric.margen)}',
          style: const TextStyle(color: NX.muted, fontSize: 11),
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progreso,
          minHeight: 6,
          backgroundColor: NX.field,
          color: NX.purple,
        ),
      ]),
    );
  }
}

class _ReporteBar extends StatelessWidget {
  final String label;
  final DashboardMetric metric;
  final double maxValue;
  final bool porUnidades;
  const _ReporteBar({
    required this.label,
    required this.metric,
    required this.maxValue,
    required this.porUnidades,
  });

  @override
  Widget build(BuildContext context) {
    final value = porUnidades ? metric.cantidad.toDouble() : metric.valor;
    final progress =
        maxValue == 0 ? 0.0 : (value / maxValue).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
          Text(
            porUnidades
                ? '${metric.cantidad} u.'
                : '${money(metric.valor)} · ${metric.cantidad}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ]),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: progress,
          minHeight: 5,
          backgroundColor: NX.field,
          color: NX.blue,
        ),
      ]),
    );
  }
}

void _paintText(
    Canvas canvas, String text, Offset center, double fontSize, Color color) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
          fontSize: fontSize, color: color, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 52);
  painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy));
}
