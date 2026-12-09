import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'pickers.dart';

class _Stepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final Color? color;
  const _Stepper({required this.value, required this.onChanged, this.color});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
        ),
        SizedBox(width: 30, child: Center(child: Text('$value', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color ?? NX.text)))),
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline, color: NX.blue), onPressed: () => onChanged(value + 1)),
      ]);
}

// ═══════════════════════ RECEPCIÓN DE MERCANCÍA (HU_M14, HU_M23) ═══════════════════════

class RecepcionListScreen extends StatelessWidget {
  const RecepcionListScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final l = store.compras.where((c) => c.recepcionable).toList();
          return Scaffold(
            appBar: AppBar(title: const Text('Recepcionar mercancía')),
            body: l.isEmpty
                ? const EmptyState('No hay compras pendientes o en tránsito para recepcionar.', icon: Icons.inventory_outlined)
                : ListView(padding: const EdgeInsets.all(16), children: [
                    const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Selecciona la compra que vas a recepcionar:', style: TextStyle(color: NX.muted))),
                    ...l.map((c) => NxCard(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecepcionDetalleScreen(c))),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('Compra #${c.id} · ${c.proveedor.nombre}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${fdate(c.fecha)} · ${c.detalle.length} productos · ${money(c.total)}', style: const TextStyle(color: NX.muted, fontSize: 12)),
                              ]),
                            ),
                            EstadoChip(c.estado),
                          ]),
                        )),
                  ]),
          );
        },
      );
}

class RecepcionDetalleScreen extends StatefulWidget {
  final Compra compra;
  const RecepcionDetalleScreen(this.compra, {super.key});
  @override
  State<RecepcionDetalleScreen> createState() => _RecepcionDetalleState();
}

class _RecepcionDetalleState extends State<RecepcionDetalleScreen> {
  late final Map<int, int> _rec = {for (final l in widget.compra.detalle) l.producto.id: 0};
  final _novedad = TextEditingController();

  bool get _hayDiferencias => widget.compra.detalle.any((l) => _rec[l.producto.id] != l.cantidad);

  Future<void> _escanear() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final l = widget.compra.detalle.where((x) => x.producto.codigoBarras == code).firstOrNull;
    if (l == null) {
      snack(context, 'El producto escaneado no pertenece a esta compra.', error: true);
    } else {
      setState(() => _rec[l.producto.id] = _rec[l.producto.id]! + 1); // CA_M14_02
    }
  }

  Future<void> _confirmar() async {
    if (_hayDiferencias && _novedad.text.trim().isEmpty) {
      snack(context, 'Hay diferencias: registra la novedad antes de confirmar.', error: true);
      return;
    }
    final ok = await confirmDialog(context, 'Confirmar recepción', 'Las cantidades recibidas se cargarán al stock y la compra pasará a "Recibida".');
    if (!ok || !mounted) return;
    final hecho = await guardar(
        context,
        () => store.recepcionar(
            widget.compra, _rec, _hayDiferencias ? _novedad.text.trim() : null),
        exito: 'Existencias cargadas correctamente.');
    if (hecho && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _novedad.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.compra;
    return Scaffold(
      appBar: AppBar(title: Text('Recepción compra #${c.id}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(c.proveedor.nombre, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _escanear, icon: const Icon(Icons.qr_code_scanner), label: const Text('Escanear producto recibido')),
        const SizedBox(height: 10),
        ...c.detalle.map((l) {
          final r = _rec[l.producto.id]!;
          final dif = r - l.cantidad;
          final col = dif == 0 ? NX.ok : (dif < 0 ? NX.danger : NX.warn);
          return NxCard(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.producto.nombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text('Pedido: ${l.cantidad}${dif == 0 ? ' · completo' : ' · diferencia ${dif > 0 ? '+' : ''}$dif'}', style: TextStyle(color: col, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
              _Stepper(value: r, color: col, onChanged: (v) => setState(() => _rec[l.producto.id] = v)),
            ]),
          );
        }),
        if (_hayDiferencias) ...[
          const SizedBox(height: 6),
          NxField(label: 'Novedad (obligatoria si hay diferencias)', controller: _novedad, maxLines: 2, hint: 'Ej.: faltaron 2 unidades, el proveedor las enviará después'),
        ],
        const SizedBox(height: 6),
        GradientButton(label: 'Confirmar recepción', icon: Icons.check_circle_outline, onPressed: _confirmar),
      ]),
    );
  }
}

// ═══════════════════════ INVENTARIO CIEGO (HU_M15) ═══════════════════════

class InventarioCiegoScreen extends StatefulWidget {
  const InventarioCiegoScreen({super.key});
  @override
  State<InventarioCiegoScreen> createState() => _InventarioCiegoState();
}

class _InventarioCiegoState extends State<InventarioCiegoScreen> {
  int _fase = 0; // 0 intro · 1 conteo · 2 resultados
  final Map<int, int> _conteo = {};

  Producto _prod(int id) => store.productos.firstWhere((p) => p.id == id);

  void _sumar(Producto p) => setState(() => _conteo[p.id] = (_conteo[p.id] ?? 0) + 1);

  Future<void> _escanear() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    final p = store.porCodigo(code);
    if (p == null) {
      snack(context, 'Código $code no registrado.', error: true);
    } else {
      _sumar(p); // CA_M15_02
    }
  }

  Future<void> _agregar() async {
    final p = await pickProducto(context, soloActivos: false);
    if (p != null) _sumar(p);
  }

  Future<void> _ajustar() async {
    final ok = await confirmDialog(context, 'Ajustar existencias', 'Se actualizarán las existencias de los productos contados y se registrará el movimiento de ajuste.', ok: 'Ajustar');
    if (!ok || !mounted) return;
    final n = await conCarga(context, () => store.ajustarInventario(_conteo));
    if (n == null || !mounted) return;
    snack(context,
        n == 0 ? 'Conteo registrado: no hubo diferencias.' : 'Inventario ajustado: $n productos con movimiento de ajuste.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Inventario ciego')),
        body: switch (_fase) { 0 => _intro(), 1 => _conteoView(), _ => _resultados() },
      );

  Widget _intro() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.visibility_off_outlined, size: 56, color: NX.blue),
          const SizedBox(height: 14),
          const Text('Conteo sin ver las existencias del sistema', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const Text('Escanea cada producto para sumar una unidad al conteo. Al finalizar compararemos tu conteo físico con el stock registrado.', textAlign: TextAlign.center, style: TextStyle(color: NX.muted)),
          const SizedBox(height: 24),
          GradientButton(label: 'Iniciar inventario ciego', onPressed: () => setState(() => _fase = 1)),
        ]),
      );

  Widget _conteoView() {
    final ids = _conteo.keys.toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _escanear, icon: const Icon(Icons.qr_code_scanner), label: const Text('Escanear'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: _agregar, icon: const Icon(Icons.add), label: const Text('Agregar'))),
        ]),
      ),
      Expanded(
        child: ids.isEmpty
            ? const EmptyState('Aún no has contado productos.\nEscanea o agrega uno para comenzar.', icon: Icons.qr_code_2)
            : ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                ...ids.map((id) {
                  final p = _prod(id);
                  return NxCard(
                    child: Row(children: [
                      Expanded(child: Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                      _Stepper(value: _conteo[id]!, onChanged: (v) => setState(() => v == 0 ? _conteo.remove(id) : _conteo[id] = v)),
                    ]),
                  );
                }),
                const SizedBox(height: 80),
              ]),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: GradientButton(label: 'Finalizar conteo (${_conteo.length})', onPressed: _conteo.isEmpty ? null : () => setState(() => _fase = 2)),
        ),
      ),
    ]);
  }

  Widget _resultados() {
    final filas = _conteo.entries.map((e) {
      final p = _prod(e.key);
      return (p: p, sistema: p.existencias, contado: e.value, dif: e.value - p.existencias);
    }).toList();
    final faltantes = filas.where((f) => f.dif < 0).length;
    final sobrantes = filas.where((f) => f.dif > 0).length;
    final sinContar = store.productos.where((p) => p.activo && !_conteo.containsKey(p.id)).length;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(14), children: [
          Row(children: [
            _Resumen('Faltantes', '$faltantes', NX.danger),
            _Resumen('Sobrantes', '$sobrantes', NX.warn),
            _Resumen('Sin diferencia', '${filas.length - faltantes - sobrantes}', NX.ok),
          ]),
          const SizedBox(height: 10),
          ...filas.map((f) {
            final c = f.dif == 0 ? NX.ok : (f.dif < 0 ? NX.danger : NX.warn);
            return NxCard(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.p.nombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text('Sistema: ${f.sistema} · Contado: ${f.contado}', style: const TextStyle(color: NX.muted, fontSize: 12)),
                  ]),
                ),
                Text(f.dif == 0 ? 'OK' : (f.dif > 0 ? '+${f.dif}' : '${f.dif}'), style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
            );
          }),
          if (sinContar > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('$sinContar productos activos no se contaron y no serán modificados.', style: const TextStyle(color: NX.muted, fontSize: 12)),
            ),
        ]),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => setState(() => _fase = 1), child: const Text('Seguir contando'))),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: GradientButton(label: 'Ajustar existencias', onPressed: _ajustar)),
          ]),
        ),
      ),
    ]);
  }
}

class _Resumen extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Resumen(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w800)),
            Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
