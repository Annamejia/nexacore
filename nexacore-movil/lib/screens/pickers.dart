import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:share_plus/share_plus.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ESCÁNER DE CÓDIGO DE BARRAS (HU_M07) con la cámara del teléfono.
// Si no hay permiso de cámara (CA_M07_02) se puede digitar el código.
// ─────────────────────────────────────────────────────────────────────────────
Future<String?> scanBarcode(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ScannerSheet(),
    );

class _ScannerSheet extends StatefulWidget {
  const _ScannerSheet();
  @override
  State<_ScannerSheet> createState() => _ScannerSheetState();
}

class _ScannerSheetState extends State<_ScannerSheet> {
  final _manual = TextEditingController();
  final _camara = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );
  bool _leido = false;
  bool _sinCamara = false;

  @override
  void dispose() {
    _camara.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _detectar(BarcodeCapture captura) {
    if (_leido) return;
    final valor = captura.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .where((v) => v.trim().isNotEmpty)
        .firstOrNull;
    if (valor == null) return;
    _leido = true;
    Navigator.pop(context, valor.trim());
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottom),
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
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
              const Text('Escanear código de barras',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (!_sinCamara)
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 230,
                    width: double.infinity,
                    child: Stack(alignment: Alignment.center, children: [
                      MobileScanner(
                        controller: _camara,
                        onDetect: _detectar,
                        errorBuilder: (context, error) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) setState(() => _sinCamara = true);
                          });
                          return const SizedBox.shrink();
                        },
                      ),
                      IgnorePointer(
                        child: Container(
                          width: 250,
                          height: 120,
                          decoration: BoxDecoration(
                              border: Border.all(color: NX.cyan, width: 2),
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const Positioned(
                          bottom: 10,
                          child: Text('Apunta la cámara al código',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 12))),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: IconButton(
                          tooltip: 'Linterna',
                          color: Colors.white,
                          icon: const Icon(Icons.flashlight_on_outlined),
                          onPressed: () => _camara.toggleTorch(),
                        ),
                      ),
                    ]),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: NX.warn.withAlpha(30),
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                            'No hay acceso a la cámara. Concede el permiso en los ajustes del teléfono o digita el código manualmente.',
                            style: TextStyle(fontSize: 13)),
                        TextButton(
                            onPressed: openAppSettings,
                            child: const Text('Abrir ajustes')),
                      ]),
                ),
              const SizedBox(height: 14),
              NxField(
                  label: 'Digitar código manualmente',
                  controller: _manual,
                  keyboard: TextInputType.number,
                  formatters: [onlyDigits],
                  requiredMark: false),
              GradientButton(
                label: 'Usar este código',
                onPressed: () {
                  if (_manual.text.trim().isEmpty) {
                    snack(context, 'Digita un código o usa el escáner',
                        error: true);
                    return;
                  }
                  Navigator.pop(context, _manual.text.trim());
                },
              ),
            ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SELECTOR DE PRODUCTO (búsqueda por nombre/código + escáner)
// ─────────────────────────────────────────────────────────────────────────────
Future<Producto?> pickProducto(BuildContext context,
        {bool soloActivos = true, List<Producto>? lista}) =>
    showModalBottomSheet<Producto>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProductPicker(soloActivos: soloActivos, lista: lista),
    );

class _ProductPicker extends StatefulWidget {
  final bool soloActivos;
  final List<Producto>? lista;
  const _ProductPicker({required this.soloActivos, this.lista});
  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final base = widget.lista ?? store.productos;
    final items = base
        .where((p) =>
            (!widget.soloActivos || p.activo) &&
            (q.isEmpty ||
                p.nombre.toLowerCase().contains(q.toLowerCase()) ||
                p.codigoBarras.contains(q)))
        .toList();
    return DraggableScrollableSheet(
      initialChildSize: .8,
      minChildSize: .5,
      maxChildSize: .95,
      builder: (_, sc) => Container(
        decoration: const BoxDecoration(
            color: NX.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(children: [
          Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                  color: NX.border, borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 12),
          SearchBarNx(
            hint: 'Buscar por nombre o código',
            onChanged: (v) => setState(() => q = v),
            onScan: () async {
              final code = await scanBarcode(context);
              if (code == null || !context.mounted) return;
              final p = store.porCodigo(code);
              if (p == null) {
                snack(context, 'Código $code no registrado', error: true);
              } else {
                Navigator.pop(context, p);
              }
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? const EmptyState(
                    'No se encontraron productos con ese criterio.')
                : ListView.builder(
                    controller: sc,
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final p = items[i];
                      return NxCard(
                        onTap: () => Navigator.pop(context, p),
                        child: Row(children: [
                          const _ProdAvatar(),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  Text(
                                      'Existencias: ${p.existencias} · ${money(p.precioVenta)}',
                                      style: const TextStyle(
                                          color: NX.muted, fontSize: 12)),
                                ]),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

class _ProdAvatar extends StatelessWidget {
  const _ProdAvatar();
  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
            color: NX.pill, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.inventory_2_outlined, color: NX.blue),
      );
}

class ProdAvatar extends StatelessWidget {
  const ProdAvatar({super.key});
  @override
  Widget build(BuildContext context) => const _ProdAvatar();
}

// ─────────────────────────────────────────────────────────────────────────────
// SELECTOR GENÉRICO CON BÚSQUEDA (proveedor / cliente)
// ─────────────────────────────────────────────────────────────────────────────
Future<T?> pickFrom<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T) label,
  String Function(T)? sub,
  Widget? footer,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GenericPicker<T>(
          title: title, items: items, label: label, sub: sub, footer: footer),
    );

class _GenericPicker<T> extends StatefulWidget {
  final String title;
  final List<T> items;
  final String Function(T) label;
  final String Function(T)? sub;
  final Widget? footer;
  const _GenericPicker(
      {required this.title,
      required this.items,
      required this.label,
      this.sub,
      this.footer});
  @override
  State<_GenericPicker<T>> createState() => _GenericPickerState<T>();
}

class _GenericPickerState<T> extends State<_GenericPicker<T>> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final list = widget.items
        .where((e) =>
            q.isEmpty ||
            '${widget.label(e)} ${widget.sub?.call(e) ?? ''}'
                .toLowerCase()
                .contains(q.toLowerCase()))
        .toList();
    return DraggableScrollableSheet(
      initialChildSize: .7,
      minChildSize: .4,
      maxChildSize: .92,
      builder: (_, sc) => Container(
        decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : NX.bg,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(children: [
          Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 10),
          Align(
              alignment: Alignment.centerLeft,
              child: Text(widget.title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800))),
          const SizedBox(height: 10),
          SearchBarNx(hint: 'Buscar', onChanged: (v) => setState(() => q = v)),
          const SizedBox(height: 8),
          if (widget.footer != null) widget.footer!,
          Expanded(
            child: list.isEmpty
                ? const EmptyState('Sin resultados.')
                : ListView.builder(
                    controller: sc,
                    itemCount: list.length,
                    itemBuilder: (_, i) => NxCard(
                      onTap: () => Navigator.pop(context, list[i]),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.label(list[i]),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            if (widget.sub != null)
                              Text(widget.sub!(list[i]),
                                  style: const TextStyle(
                                      color: NX.muted, fontSize: 12)),
                          ]),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FOTO DEL PRODUCTO desde la galería o la cámara (se sube al servidor al guardar).
// ─────────────────────────────────────────────────────────────────────────────
class FotoProductoField extends StatelessWidget {
  final bool tieneFoto;
  final Uint8List? fotoBytes;
  final String? fotoUrl;
  final ValueChanged<ArchivoLocal> onChanged;
  const FotoProductoField(
      {super.key,
      required this.tieneFoto,
      required this.onChanged,
      this.fotoBytes,
      this.fotoUrl});

  Future<void> _elegir(BuildContext context, ImageSource source) async {
    try {
      final xfile = await ImagePicker()
          .pickImage(source: source, imageQuality: 85, maxWidth: 1600);
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (context.mounted) {
          snack(context, 'La imagen supera el tamaño máximo de 5 MB.',
              error: true);
        }
        return;
      }
      final formato = formatoImagen(bytes);
      if (formato == null) {
        if (context.mounted) {
          snack(context,
              'Formato de imagen no permitido. Usa una foto JPG, PNG, WEBP o GIF.',
              error: true);
        }
        return;
      }
      // El nombre lleva la extensión del formato real de la imagen.
      final base = xfile.name.contains('.')
          ? xfile.name.substring(0, xfile.name.lastIndexOf('.'))
          : xfile.name;
      onChanged(ArchivoLocal('$base.${formato.$2}', bytes));
    } catch (_) {
      if (context.mounted) {
        snack(context,
            'No se pudo acceder a la ${source == ImageSource.camera ? 'cámara' : 'galería'}. Revisa los permisos de la app.',
            error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: tieneFoto ? NX.gradient : null,
              color: tieneFoto ? null : NX.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: NX.border),
            ),
            child: fotoBytes != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.memory(fotoBytes!, fit: BoxFit.cover))
                : fotoUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.network(Api.url(fotoUrl!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.image_outlined,
                                color: Colors.white)))
                    : Icon(tieneFoto ? Icons.image : Icons.image_outlined,
                        color: tieneFoto ? Colors.white : NX.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (c) => SafeArea(
                          child: Wrap(children: [
                        ListTile(
                            leading: const Icon(Icons.photo_library_outlined),
                            title: const Text('Elegir de galería'),
                            onTap: () {
                              Navigator.pop(c);
                              _elegir(context, ImageSource.gallery);
                            }),
                        ListTile(
                            leading: const Icon(Icons.photo_camera_outlined),
                            title: const Text('Tomar foto'),
                            onTap: () {
                              Navigator.pop(c);
                              _elegir(context, ImageSource.camera);
                            })
                      ]))),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(tieneFoto ? 'Cambiar foto' : 'Subir foto'),
            ),
          ),
        ]),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// COMPROBANTE DE PAGO (HU_M35): JPG / PNG / PDF, máx. 5 MB
// ─────────────────────────────────────────────────────────────────────────────
String? validarComprobante(String nombre, int bytes) {
  final ext = nombre.split('.').last.toLowerCase();
  if (!['jpg', 'jpeg', 'png', 'pdf'].contains(ext)) {
    return 'Formato no permitido. Usa JPG, PNG o PDF.';
  }
  if (bytes > 5 * 1024 * 1024) {
    return 'El archivo supera el tamaño máximo de 5 MB.';
  }
  if (bytes == 0) return 'El archivo está vacío.';
  return null;
}

/// Toma una foto o elige un archivo, lo valida y muestra la vista previa.
/// Devuelve el archivo confirmado (o null si se cancela).
Future<ArchivoLocal?> adjuntarComprobanteSheet(BuildContext context) async {
  while (true) {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: NX.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          const Text('Adjuntar comprobante de pago',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar fotografía'),
              onTap: () => Navigator.pop(c, 'camara')),
          ListTile(
              leading: const Icon(Icons.attach_file),
              title:
                  const Text('Seleccionar archivo (JPG, PNG, PDF · máx. 5 MB)'),
              onTap: () => Navigator.pop(c, 'archivo')),
        ]),
      ),
    );
    if (opcion == null || !context.mounted) return null;
    ArchivoLocal? archivo;
    try {
      if (opcion == 'camara') {
        final x = await ImagePicker().pickImage(
            source: ImageSource.camera, imageQuality: 80, maxWidth: 1800);
        if (x != null) {
          archivo = ArchivoLocal('comprobante_${DateTime.now().millisecondsSinceEpoch}.jpg',
              await x.readAsBytes());
        }
      } else {
        // Se permite cualquier archivo para poder explicar por qué no sirve (CA_M35_02).
        final f = await FilePicker.pickFile();
        if (f != null) archivo = ArchivoLocal(f.name, await f.xFile.readAsBytes());
      }
    } catch (_) {
      if (context.mounted) {
        snack(context,
            'No se pudo abrir la ${opcion == 'camara' ? 'cámara' : 'selección de archivos'}. Revisa los permisos de la app.',
            error: true);
      }
      return null;
    }
    if (archivo == null || !context.mounted) return null;
    final err = validarComprobante(archivo.nombre, archivo.bytes.length);
    if (err != null) {
      snack(context, err, error: true);
      return null;
    }
    final a = archivo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Vista previa del comprobante'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!a.esPdf)
            ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: Image.memory(a.bytes, fit: BoxFit.contain))
          else
            const Icon(Icons.picture_as_pdf_outlined,
                size: 56, color: NX.danger),
          const SizedBox(height: 10),
          Text('${a.nombre}\n${(a.bytes.length / 1024 / 1024).toStringAsFixed(2)} MB',
              textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Reemplazar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmar')),
        ],
      ),
    );
    if (ok == true) return a;
    if (ok == null || !context.mounted) return null;
    // "Reemplazar": vuelve a elegir.
  }
}

/// Muestra el comprobante de una venta (imagen en pantalla; PDF se abre / comparte).
Future<void> verComprobante(BuildContext context, Venta v) async {
  final bytes = await conCarga(context, () => store.descargarComprobante(v),
      texto: 'Descargando comprobante…');
  if (bytes == null || !context.mounted) return;
  final nombre = v.comprobanteLocal?.nombre ?? v.comprobante ?? 'comprobante';
  final esPdf = bytes.length > 4 && utf8.decode(bytes.sublist(0, 4), allowMalformed: true) == '%PDF';
  if (esPdf) {
    await compartirBytes(bytes, nombre.endsWith('.pdf') ? nombre : '$nombre.pdf',
        'application/pdf', 'Comprobante de pago venta #${v.id}');
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      insetPadding: const EdgeInsets.all(14),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
          child: Row(children: [
            Expanded(
                child: Text('Comprobante venta #${v.id}',
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            IconButton(
                icon: const Icon(Icons.share_outlined),
                onPressed: () => compartirBytes(
                    bytes, nombre, 'image/jpeg', 'Comprobante venta #${v.id}')),
            IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(c)),
          ]),
        ),
        Flexible(
          child: InteractiveViewer(
              child: Image.memory(bytes, fit: BoxFit.contain)),
        ),
        const SizedBox(height: 12),
      ]),
    ),
  );
}

/// Abre el menú del sistema para compartir o guardar un archivo generado.
Future<void> compartirBytes(
    Uint8List bytes, String nombre, String mime, String asunto) async {
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, name: nombre, mimeType: mime)],
    fileNameOverrides: [nombre],
    subject: asunto,
  ));
}

// ─────────────────────────────────────────────────────────────────────────────
// IMPRESIÓN BLUETOOTH (HU_M30) en impresora térmica ESC/POS de 58 u 80 mm.
// ─────────────────────────────────────────────────────────────────────────────
Future<void> imprimirComprobante(BuildContext context, Venta v) async {
  // CA_M30_02: solicitar el permiso de Bluetooth.
  final permisos = await [
    Permission.bluetoothConnect,
    Permission.bluetoothScan,
  ].request();
  if (!context.mounted) return;
  if (permisos.values.any((s) => s.isPermanentlyDenied)) {
    final ir = await confirmDialog(context, 'Permiso de Bluetooth',
        'Para imprimir necesitas permitir el acceso a dispositivos cercanos (Bluetooth) en los ajustes del teléfono.',
        ok: 'Abrir ajustes');
    if (ir) openAppSettings();
    return;
  }
  if (permisos.values.any((s) => s.isDenied)) {
    snack(context, 'Sin permiso de Bluetooth no se puede imprimir.',
        error: true);
    return;
  }
  if (!await PrintBluetoothThermal.bluetoothEnabled) {
    if (context.mounted) {
      snack(context, 'Activa el Bluetooth del teléfono para imprimir.',
          error: true);
    }
    return;
  }
  final emparejadas = await PrintBluetoothThermal.pairedBluetooths;
  if (!context.mounted) return;
  if (emparejadas.isEmpty) {
    snack(context,
        'No hay impresoras emparejadas. Emparéjala primero en los ajustes de Bluetooth del teléfono.',
        error: true);
    return;
  }
  final printer = await pickFrom<BluetoothInfo>(
    context,
    title: 'Impresoras Bluetooth emparejadas',
    items: emparejadas,
    label: (e) => e.name.isEmpty ? 'Dispositivo sin nombre' : e.name,
    sub: (e) => e.macAdress,
  );
  if (printer == null || !context.mounted) return;
  final ok = await conCarga<bool>(context, () async {
    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }
    final conectado = await PrintBluetoothThermal.connect(
        macPrinterAddress: printer.macAdress);
    if (!conectado) {
      throw const ApiError(0,
          'No se pudo conectar con la impresora. Verifica que esté encendida y cerca.');
    }
    final enviado = await PrintBluetoothThermal.writeBytes(ticketVenta(v));
    await PrintBluetoothThermal.disconnect;
    if (!enviado) throw const ApiError(0, 'La impresora no recibió el comprobante.');
    return true;
  }, texto: 'Imprimiendo…');
  if (ok == true && context.mounted) {
    snack(context, 'Comprobante de la venta #${v.id} enviado a ${printer.name}');
  }
}

/// Comprobante en comandos ESC/POS (32 columnas, sin tildes para cualquier impresora).
List<int> ticketVenta(Venta v) {
  const ancho = 32;
  final out = <int>[0x1B, 0x40]; // inicializar
  String limpio(String s) {
    const de = 'áéíóúÁÉÍÓÚñÑüÜ°';
    const a = 'aeiouAEIOUnNuUo';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = de.indexOf(ch);
      final c = i >= 0 ? a[i] : ch;
      b.write(c.codeUnitAt(0) < 128 ? c : '?');
    }
    return b.toString();
  }

  void texto(String s, {bool negrita = false, bool centro = false, bool grande = false}) {
    out.addAll([0x1B, 0x61, centro ? 1 : 0]);
    out.addAll([0x1B, 0x45, negrita ? 1 : 0]);
    out.addAll([0x1D, 0x21, grande ? 0x11 : 0x00]);
    out.addAll(latin1.encode('${limpio(s)}\n'));
  }

  String fila(String izq, String der) {
    final espacio = ancho - izq.length - der.length;
    if (espacio >= 1) return '$izq${' ' * espacio}$der';
    return '${izq.substring(0, (ancho - der.length - 1).clamp(0, izq.length))} $der';
  }

  final linea = '-' * ancho;
  final f = v.fechaVenta;
  String dos(int n) => n.toString().padLeft(2, '0');
  texto('NEXACORE', negrita: true, centro: true, grande: true);
  texto('Tecnologia a tu alcance', centro: true);
  texto('Comprobante de pago', centro: true);
  texto(linea);
  texto('Venta #${v.id}', negrita: true);
  texto('Fecha: ${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}');
  texto('Cliente: ${v.cliente.nombre}');
  if (v.cliente.documento.isNotEmpty) texto('Documento: ${v.cliente.documento}');
  texto('Pago: ${v.metodoPago}');
  texto(linea);
  for (final l in v.detalle) {
    texto(l.producto.nombre);
    texto(fila('  ${l.cantidad} x ${money(l.precioUnitario)}', money(l.subtotal)));
  }
  texto(linea);
  texto(fila('Subtotal', money(v.subtotal)));
  texto(fila('IVA', money(v.iva)));
  texto(fila('TOTAL', money(v.total)), negrita: true);
  texto(linea);
  texto('Gracias por tu compra', centro: true);
  out.addAll([0x1B, 0x64, 4]); // avanzar papel
  out.addAll([0x1D, 0x56, 0x42, 0x00]); // corte (si la impresora lo tiene)
  return out;
}

/// Vuelve a cargar los datos del servidor (deslizar hacia abajo).
Future<void> refrescarDatos(BuildContext context) async {
  try {
    await store.recargar();
  } catch (e) {
    if (context.mounted) snack(context, '$e', error: true);
  }
}
