import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import 'pickers.dart';

/// Botón de rango de fechas con opción de limpiar (filtros de compras y ventas).
class DateRangeChip extends StatelessWidget {
  final DateTimeRange? value;
  final ValueChanged<DateTimeRange?> onChanged;
  const DateRangeChip(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          InputChip(
            avatar: const Icon(Icons.date_range, size: 18),
            label: Text(value == null
                ? 'Fechas'
                : '${fdate(value!.start)} – ${fdate(value!.end)}'),
            onPressed: () async {
              final r = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
                initialDateRange: value,
              );
              if (r != null) onChanged(r);
            },
            onDeleted: value == null ? null : () => onChanged(null),
          ),
        ],
      );
}

bool enRango(DateTime d, DateTimeRange? r) {
  if (r == null) return true;
  final ini = DateTime(r.start.year, r.start.month, r.start.day);
  final fin =
      DateTime(r.end.year, r.end.month, r.end.day).add(const Duration(days: 1));
  return !d.isBefore(ini) && d.isBefore(fin);
}

const _ivas = <double>[0.19, 0.05, 0.0];
String ivaLabel(double v) => '${(v * 100).round()} %';

/// Ventana "Registrar producto" del tablero (compra y venta):
/// producto · cantidad (− 1 +) · precio unitario · IVA del producto · subtotal.
/// [onSave] devuelve un mensaje de error o null si todo salió bien.
Future<void> showLineaSheet(
  BuildContext context, {
  required bool venta,
  required double ivaDefault,
  Producto? inicial,
  required String? Function(Producto p, int cant, double precio, double ivaPct)
      onSave,
}) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: NX.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _LineaSheet(
          venta: venta,
          ivaDefault: ivaDefault,
          inicial: inicial,
          onSave: onSave),
    );

class _LineaSheet extends StatefulWidget {
  final bool venta;
  final double ivaDefault;
  final Producto? inicial;
  final String? Function(Producto, int, double, double) onSave;
  const _LineaSheet(
      {required this.venta,
      required this.ivaDefault,
      required this.onSave,
      this.inicial});
  @override
  State<_LineaSheet> createState() => _LineaSheetState();
}

class _LineaSheetState extends State<_LineaSheet> {
  Producto? _p;
  int _cant = 1;
  final _precio = TextEditingController();
  late double _iva = widget.ivaDefault;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.inicial != null) _setProducto(widget.inicial!);
  }

  void _setProducto(Producto p) {
    _p = p;
    _precio.text =
        (widget.venta ? p.precioVenta : p.precioCompra).round().toString();
  }

  Future<void> _elegir({bool escanear = false}) async {
    Producto? p;
    if (escanear) {
      final code = await scanBarcode(context);
      if (code == null) return;
      p = store.porCodigo(code);
      if (p == null && mounted) {
        snack(context, 'Código $code no registrado', error: true);
        return;
      }
    } else {
      p = await pickProducto(context);
    }
    if (p != null) setState(() => _setProducto(p!));
  }

  double get _precioNum => double.tryParse(_precio.text) ?? 0;
  double get _subtotal => _cant * _precioNum;

  void _guardar() {
    if (_p == null) return setState(() => _error = 'Selecciona un producto');
    if (_cant <= 0 || _precioNum <= 0)
      return setState(() =>
          _error = 'La cantidad y el precio unitario deben ser mayores a cero');
    final err = widget.onSave(_p!, _cant, _precioNum, _iva);
    if (err != null) return setState(() => _error = err);
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _precio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                            color: NX.border,
                            borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 14),
                const Text('Registrar producto',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                const Text('Producto *',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                InkWell(
                  onTap: _elegir,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      suffixIcon: IconButton(
                          icon:
                              const Icon(Icons.qr_code_scanner, color: NX.blue),
                          onPressed: () => _elegir(escanear: true)),
                    ),
                    child: Text(
                        _p?.nombre ?? 'Selecciona o escanea un producto',
                        style: TextStyle(
                            color: _p == null
                                ? const Color(0xFF94A3B8)
                                : NX.text)),
                  ),
                ),
                if (_p != null && widget.venta)
                  Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Existencias disponibles: ${_p!.existencias}',
                          style:
                              const TextStyle(color: NX.muted, fontSize: 12))),
                const SizedBox(height: 14),
                Row(children: [
                  const Expanded(
                      child: Text('Cantidad',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  IconButton(
                      onPressed:
                          _cant > 1 ? () => setState(() => _cant--) : null,
                      icon: const Icon(Icons.remove_circle_outline)),
                  SizedBox(
                      width: 34,
                      child: Center(
                          child: Text('$_cant',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)))),
                  IconButton(
                      onPressed: () => setState(() => _cant++),
                      icon:
                          const Icon(Icons.add_circle_outline, color: NX.blue)),
                ]),
                const SizedBox(height: 6),
                NxField(
                  label: 'Precio unitario',
                  controller: _precio,
                  keyboard: TextInputType.number,
                  formatters: [onlyDigits],
                  readOnly: widget.venta,
                  onChanged: (_) => setState(() {}),
                ),
                NxDropdown<double>(
                  label: 'IVA del producto',
                  value: _iva,
                  items: _ivas
                      .map((e) =>
                          DropdownMenuItem(value: e, child: Text(ivaLabel(e))))
                      .toList(),
                  onChanged:
                      widget.venta ? null : (v) => setState(() => _iva = v!),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: NX.field, borderRadius: BorderRadius.circular(14)),
                  child: Column(children: [
                    KeyValue('Subtotal', money(_subtotal)),
                    KeyValue(
                        'IVA (${ivaLabel(_iva)})', money(_subtotal * _iva)),
                    KeyValue('Total', money(_subtotal * (1 + _iva)),
                        bold: true),
                  ]),
                ),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(_error!,
                          style: const TextStyle(
                              color: NX.danger,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5))),
                const SizedBox(height: 14),
                GradientButton(label: 'Registrar', onPressed: _guardar),
              ]),
        ),
      );
}

/// Línea de tiempo de los cambios de estado (fecha, responsable y motivo).
class HistorialCard extends StatelessWidget {
  final List<HistorialEstado> historial;
  const HistorialCard(this.historial, {super.key});

  @override
  Widget build(BuildContext context) => NxCard(
        child: Column(
          children: [
            for (final h in historial.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.circle,
                          size: 10, color: EstadoChip.colorOf(h.estado)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h.estado,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13)),
                              Text(
                                  '${fdate(h.fecha)} ${h.fecha.hour.toString().padLeft(2, '0')}:${h.fecha.minute.toString().padLeft(2, '0')} · ${h.responsable}',
                                  style: const TextStyle(
                                      color: NX.muted, fontSize: 11.5)),
                              if (h.detalle != null && h.detalle!.isNotEmpty)
                                Text(h.detalle!,
                                    style: const TextStyle(fontSize: 12)),
                            ]),
                      ),
                    ]),
              ),
          ],
        ),
      );
}
