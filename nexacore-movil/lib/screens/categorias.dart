import 'package:flutter/material.dart';
import '../core/store.dart';
import '../core/theme.dart';

class CategoriasScreen extends StatelessWidget {
  const CategoriasScreen({super.key});

  Future<void> _crearCategoria(BuildContext context) async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => const _NuevaCategoriaDialog(),
    );

    if (nombre == null || !context.mounted) return;
    final error = await conCarga(context, () => store.agregarCategoria(nombre));
    if (!context.mounted) return;
    if (error != null) {
      snack(context, error, error: true);
      return;
    }
    snack(context, 'Categoría creada correctamente.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Categorías')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _crearCategoria(context),
            icon: const Icon(Icons.add),
            label: const Text('Agregar categoría'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              const Text(
                'Administra las categorías disponibles para clasificar productos.',
                style: TextStyle(color: NX.muted),
              ),
              const SizedBox(height: 12),
              ...store.categorias.map((categoria) {
                final productos = store.productos
                    .where((producto) => producto.idCategoria == categoria.id)
                    .length;
                return NxCard(
                  child: Row(children: [
                    CircleAvatar(
                      backgroundColor: NX.blue.withAlpha(20),
                      child:
                          const Icon(Icons.category_outlined, color: NX.blue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categoria.nombre,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$productos ${productos == 1 ? 'producto' : 'productos'}',
                            style:
                                const TextStyle(color: NX.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ]),
                );
              }),
            ],
          ),
        ),
      );
}

class _NuevaCategoriaDialog extends StatefulWidget {
  const _NuevaCategoriaDialog();

  @override
  State<_NuevaCategoriaDialog> createState() => _NuevaCategoriaDialogState();
}

class _NuevaCategoriaDialogState extends State<_NuevaCategoriaDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Nueva categoría'),
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              hintText: 'Ej. Accesorios para oficina',
            ),
            validator: (value) {
              final nombre = value?.trim() ?? '';
              if (nombre.isEmpty) return 'Ingresa el nombre de la categoría.';
              if (store.categorias.any((categoria) =>
                  categoria.nombre.toLowerCase() == nombre.toLowerCase())) {
                return 'Ya existe una categoría con ese nombre.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(context, _controller.text.trim());
              }
            },
            child: const Text('Crear categoría'),
          ),
        ],
      );
}
