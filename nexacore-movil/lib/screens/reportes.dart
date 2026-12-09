import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:typed_data';
import '../core/store.dart';
import '../core/theme.dart';
import 'pickers.dart';

/// Reportes de ventas, compras y productos por categoría (HU_M41).
class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});
  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  String _tipo = 'Ventas';
  int _dias = 7;

  String _cell(Reporte r, int col, Object v) => r.money.contains(col) ? money(v as num) : '$v';

  /// Genera un CSV (se abre en Excel / Hojas de cálculo) y abre el menú
  /// del sistema para compartirlo o guardarlo en el teléfono (CA_M41_04).
  Future<void> _compartir(Reporte r) async {
    String csv(Object v) {
      final t = '$v'.replaceAll('"', '""');
      return t.contains(';') || t.contains('"') || t.contains('\n')
          ? '"$t"'
          : t;
    }

    final periodo = _dias == 7 ? 'última semana' : 'último mes';
    final b = StringBuffer('﻿') // BOM para que Excel lea las tildes
      ..writeln(csv('${r.titulo} ($periodo)'));
    for (final s in r.resumen) {
      b.writeln('${csv(s.key)};${csv(s.value)}');
    }
    b
      ..writeln()
      ..writeln(r.columnas.map(csv).join(';'));
    for (final f in r.filas) {
      // Los valores en dinero van sin formato para que la hoja los sume.
      b.writeln(List.generate(
              f.length, (i) => csv(r.money.contains(i) ? (f[i] as num).round() : f[i]))
          .join(';'));
    }
    final hoy = DateTime.now();
    final nombre =
        'reporte_${r.titulo.toLowerCase().replaceAll(' ', '_')}_${hoy.year}${hoy.month.toString().padLeft(2, '0')}${hoy.day.toString().padLeft(2, '0')}.csv';
    try {
      await compartirBytes(Uint8List.fromList(utf8.encode(b.toString())),
          nombre, 'text/csv', '${r.titulo} ($periodo)');
    } catch (e) {
      if (mounted) snack(context, 'No se pudo compartir el reporte: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = store.reporte(_tipo, _dias);
    return Scaffold(
      appBar: AppBar(title: const Text('Reportes')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(
          spacing: 8,
          children: ['Ventas', 'Compras', 'Productos por categoría']
              .map((t) => ChoiceChip(label: Text(t), selected: _tipo == t, onSelected: (_) => setState(() => _tipo = t)))
              .toList(),
        ),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: 7, label: Text('Semana')), ButtonSegment(value: 30, label: Text('Mes'))],
          selected: {_dias},
          onSelectionChanged: (s) => setState(() => _dias = s.first),
        ),
        const SizedBox(height: 14),
        if (r.resumen.isNotEmpty)
          Row(
            children: r.resumen
                .map((s) => Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(gradient: NX.heroGradient, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.key, style: const TextStyle(color: Color(0xFFA7B4DD), fontSize: 11)),
                          const SizedBox(height: 4),
                          FittedBox(child: Text(s.value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))),
                        ]),
                      ),
                    ))
                .toList(),
          ),
        SectionTitle(r.titulo),
        NxCard(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          child: r.filas.isEmpty
              ? const Padding(padding: EdgeInsets.all(14), child: Text('Sin datos en el periodo.', style: TextStyle(color: NX.muted)))
              : Table(
                  columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(1.2), 2: FlexColumnWidth(1.6)},
                  children: [
                    TableRow(
                      children: r.columnas
                          .map((c) => Padding(padding: const EdgeInsets.all(8), child: Text(c, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: NX.muted))))
                          .toList(),
                    ),
                    ...r.filas.map((f) => TableRow(
                          children: List.generate(
                            f.length,
                            (i) => Padding(padding: const EdgeInsets.all(8), child: Text(_cell(r, i, f[i]), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                          ),
                        )),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        GradientButton(label: 'Compartir / descargar reporte', icon: Icons.ios_share, onPressed: () => _compartir(r)),
      ]),
    );
  }
}
