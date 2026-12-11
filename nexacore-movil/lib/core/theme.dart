import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);

/// Colorimetría tomada de la web de NexaCore.
class NX {
  static const navy = Color(0xFF06082A);
  static const navy2 = Color(0xFF0B1040);
  static const purple = Color(0xFF8B5CF6);
  static const blue = Color(0xFF2F5BEA);
  static const sky = Color(0xFF1E9BDD);
  static const cyan = Color(0xFF22C7F0);
  static const bg = Color(0xFFDCEAFF);
  static const lightBg = Color(0xFFE0ECFF);
  static const surface = Color(0xFFF5F9FF);
  static const lightBlue = Color(0xFF3D73E6);
  static const field = Color(0xFFEDF5FF);
  static const border = Color(0xFFC9DAF2);
  static const text = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const pill = Color(0xFFD2E2FF);
  static const ok = Color(0xFF16A34A);
  static const warn = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);

  static const gradient = LinearGradient(colors: [purple, sky]);
  static const authGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [cyan, blue, purple]);
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, Color(0xFF14104A), navy2],
  );
}

ThemeData buildTheme() {
  final base = ColorScheme.fromSeed(
    seedColor: NX.blue,
    primary: NX.blue,
  ).copyWith(
    surface: NX.surface,
    onSurface: NX.text,
    surfaceContainerLowest: NX.surface,
  );
  OutlineInputBorder ob(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: NX.lightBg,
    canvasColor: NX.surface,
    popupMenuTheme: const PopupMenuThemeData(
      color: NX.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: NX.surface,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: NX.surface,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: NX.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: NX.border),
      ),
    ),
    dividerColor: NX.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: NX.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: NX.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
      border: ob(NX.border),
      enabledBorder: ob(NX.border),
      focusedBorder: ob(NX.blue),
      errorBorder: ob(NX.danger),
      focusedErrorBorder: ob(NX.danger),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: NX.surface,
      indicatorColor: NX.pill,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? NX.blue : NX.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? NX.blue : NX.muted)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: NX.blue,
      foregroundColor: Colors.white,
    ),
  );
}

ThemeData buildDarkTheme() {
  final base = ColorScheme.fromSeed(
      seedColor: NX.blue,
      brightness: Brightness.dark,
      primary: NX.sky,
      surface: const Color(0xFF11162B));
  OutlineInputBorder ob(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c));
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF080B18),
    cardColor: const Color(0xFF11162B),
    cardTheme: CardThemeData(
      color: const Color(0xFF11162B),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF29324D)),
      ),
    ),
    appBarTheme: const AppBarTheme(
        backgroundColor: NX.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF151B31),
        border: ob(const Color(0xFF29324D)),
        enabledBorder: ob(const Color(0xFF29324D)),
        focusedBorder: ob(NX.sky)),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF11162B),
        indicatorColor: NX.blue.withAlpha(60)),
  );
}

// ───────────────────────── Formatos y validaciones ─────────────────────────

String money(num v) {
  final neg = v < 0;
  final s = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}\$ $b';
}

String fdate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String? reqd(String? v, [String msg = 'Campo obligatorio']) =>
    (v == null || v.trim().isEmpty) ? msg : null;

String? validEmail(String? v) {
  if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
  return ok ? null : 'Correo no válido';
}

/// 10–20 caracteres y al menos un carácter especial (HU_M02 / CA_M02_06).
String? validPassword(String? v) {
  if (v == null || v.isEmpty) return 'Campo obligatorio';
  if (v.length < 10 || v.length > 20)
    return 'Debe tener entre 10 y 20 caracteres';
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(v))
    return 'Incluye al menos un carácter especial';
  return null;
}

final onlyDigits = FilteringTextInputFormatter.digitsOnly;

// ───────────────────────── Utilidades de UI ─────────────────────────

void snack(BuildContext c, String msg, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? NX.danger : NX.navy,
      behavior: SnackBarBehavior.floating,
    ));
}

/// Ejecuta una operación contra el servidor mostrando "Guardando…".
/// Si falla muestra el mensaje del servidor y devuelve null.
/// [exito] se muestra al terminar bien.
Future<T?> conCarga<T>(BuildContext c, Future<T> Function() accion,
    {String? exito, String texto = 'Guardando…'}) async {
  final nav = Navigator.of(c, rootNavigator: true);
  var abierto = true;
  showDialog<void>(
    context: c,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
          content: Row(children: [
        const CircularProgressIndicator(),
        const SizedBox(width: 18),
        Expanded(child: Text(texto)),
      ])),
    ),
  ).then((_) => abierto = false);
  try {
    final r = await accion();
    if (abierto) nav.pop();
    if (exito != null && c.mounted) snack(c, exito);
    return r;
  } catch (e) {
    if (abierto) nav.pop();
    if (c.mounted) snack(c, '$e', error: true);
    return null;
  }
}

/// Igual que [conCarga] para operaciones sin resultado: true si salió bien.
Future<bool> guardar(BuildContext c, Future<void> Function() accion,
        {String? exito, String texto = 'Guardando…'}) async =>
    await conCarga<bool>(c, () async {
      await accion();
      return true;
    }, exito: exito, texto: texto) ??
    false;

Future<bool> confirmDialog(BuildContext c, String title, String msg,
    {String ok = 'Confirmar', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Text(msg),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: danger ? NX.danger : NX.blue),
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Pide un motivo obligatorio (anulaciones / cancelaciones).
Future<String?> motivoDialog(BuildContext c, String title) {
  final ctrl = TextEditingController();
  final key = GlobalKey<FormState>();
  return showDialog<String>(
    context: c,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: TextFormField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Motivo (obligatorio)'),
          validator: (v) => reqd(v, 'El motivo es obligatorio'),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Volver')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: NX.danger),
          onPressed: () {
            if (key.currentState!.validate())
              Navigator.pop(c, ctrl.text.trim());
          },
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
}

// ───────────────────────── Widgets comunes ─────────────────────────

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double borderRadius;
  final double height;
  final LinearGradient? gradient;
  const GradientButton(
      {super.key,
      required this.label,
      this.onPressed,
      this.icon,
      this.loading = false,
      this.borderRadius = 14,
      this.height = 50,
      this.gradient});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: gradient ?? NX.gradient,
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
                color: NX.sky.withAlpha(60),
                blurRadius: 14,
                offset: const Offset(0, 6))
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(borderRadius),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[
                        Icon(icon, color: Colors.white, size: 20),
                        const SizedBox(width: 8)
                      ],
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Campo con la etiqueta arriba, como en la web.
class NxField extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final bool obscure;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final Widget? suffix;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onChanged;
  final bool requiredMark;
  const NxField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.validator,
    this.keyboard,
    this.obscure = false,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.suffix,
    this.formatters,
    this.onChanged,
    this.requiredMark = true,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label${requiredMark && validator != null ? ' *' : ''}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            validator: validator,
            keyboardType: keyboard,
            obscureText: obscure,
            readOnly: readOnly,
            onTap: onTap,
            maxLines: obscure ? 1 : maxLines,
            inputFormatters: formatters,
            onChanged: onChanged,
            decoration: InputDecoration(hintText: hint, suffixIcon: suffix),
          ),
        ]),
      );
}

class NxDropdown<T> extends StatelessWidget {
  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? Function(T?)? validator;
  final String? hint;
  const NxDropdown(
      {super.key,
      required this.label,
      required this.value,
      required this.items,
      required this.onChanged,
      this.validator,
      this.hint});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label${validator != null ? ' *' : ''}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface)),
          const SizedBox(height: 6),
          DropdownButtonFormField<T>(
            value: value,
            items: items,
            onChanged: onChanged,
            validator: validator,
            isExpanded: true,
            hint: hint == null ? null : Text(hint!),
            decoration: const InputDecoration(),
          ),
        ]),
      );
}

class NxCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const NxCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(14),
      this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF29324D)
                : NX.border,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withAlpha(8),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(padding: padding, child: child)),
        ),
      );
}

class EstadoChip extends StatelessWidget {
  final String estado;
  const EstadoChip(this.estado, {super.key});

  static Color colorOf(String e) {
    switch (e) {
      case 'Activo':
      case 'Aprobada':
      case 'Aceptada':
      case 'Finalizada':
      case 'Entregado':
      case 'Recibida':
        return NX.ok;
      case 'Pendiente':
      case 'Pendiente de aprobación':
      case 'Borrador':
      case 'En tránsito':
      case 'En proceso':
        return NX.warn;
      case 'Inactivo':
      case 'Anulada':
      case 'Cancelada':
      case 'Cancelado':
      case 'Rechazada':
        return NX.danger;
      default:
        return NX.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorOf(estado);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: c.withAlpha(30), borderRadius: BorderRadius.circular(20)),
      child: Text(estado,
          style:
              TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface))),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  const EmptyState(this.message, {super.key, this.icon = Icons.search_off});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: NX.muted.withAlpha(150)),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: NX.muted)),
          ]),
        ),
      );
}

class KeyValue extends StatelessWidget {
  final String k;
  final String v;
  final bool bold;
  const KeyValue(this.k, this.v, {super.key, this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 118,
              child: Text(k,
                  style: const TextStyle(color: NX.muted, fontSize: 13))),
          Expanded(
              child: Text(v,
                  style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w600))),
        ]),
      );
}

/// Lista con carga de 10 en 10 al desplazarse (CA_M10_03, CA_M19_03, CA_M32_03).
class PagedList<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext, T) itemBuilder;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;
  final String emptyMessage;
  const PagedList({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.emptyMessage,
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(14, 8, 14, 90),
  });
  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  int limit = 10;
  final sc = ScrollController();

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      if (sc.position.pixels > sc.position.maxScrollExtent - 200 &&
          limit < widget.items.length) {
        setState(() => limit += 10);
      }
    });
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PagedList<T> old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length && widget.items.length <= 10)
      limit = 10;
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.items.take(limit).toList();
    final list = shown.isEmpty
        ? ListView(children: [
            SizedBox(height: 260, child: EmptyState(widget.emptyMessage))
          ])
        : ListView.builder(
            controller: sc,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: widget.padding,
            itemCount: shown.length + (limit < widget.items.length ? 1 : 0),
            itemBuilder: (c, i) => i == shown.length
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : widget.itemBuilder(c, shown[i]),
          );
    return RefreshIndicator(
        onRefresh: widget.onRefresh ?? () async {}, child: list);
  }
}

/// Barra de búsqueda con icono de escáner opcional.
class SearchBarNx extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onScan;
  final TextEditingController? controller;
  const SearchBarNx(
      {super.key,
      required this.hint,
      required this.onChanged,
      this.onScan,
      this.controller});
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.surface
              : NX.surface,
          hintStyle: const TextStyle(color: NX.muted),
          prefixIcon: const Icon(Icons.search, color: NX.muted),
          suffixIcon: onScan == null
              ? null
              : IconButton(
                  icon: const Icon(Icons.qr_code_scanner, color: NX.blue),
                  onPressed: onScan),
        ),
      );
}

Future<DateTime?> pickDate(BuildContext c, DateTime? initial) => showDatePicker(
      context: c,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

/// Navigator global (cierre de sesión por inactividad y mensajes tras cambiar de ruta).
final navKey = GlobalKey<NavigatorState>();
