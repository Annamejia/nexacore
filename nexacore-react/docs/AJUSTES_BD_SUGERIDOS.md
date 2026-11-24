# Ajustes sugeridos al script de la base de datos

Detectados al construir el prototipo con el script actual. Conviene confirmarlos con la profesora.

1. **`Rol_Permiso`: llave primaria.** Está como `(id_rol, id_permiso)` pero la tabla también lleva `id_privilegio`; con esa llave un rol solo
   podría tener **un** privilegio por módulo. Debe ser `(id_rol, id_permiso, id_privilegio)`.
2. **`Detalle_devolucion.estado`** (`varchar(20)`): falta en el script. El prototipo usa Pendiente → En proceso → Finalizada | Rechazada.
3. **`Proveedor.Número_documento`**: está como `int`. Un NIT/cédula puede superar el rango de `int` y pierde ceros a la izquierda.
   Sugerido: `numero_documento varchar(20)` (sin tilde, como en `Usuario`).
4. **IVA.** El prototipo interpreta `iva_producto` como **porcentaje** por línea (19) y `Pedido.iva` / `Compra.iva` como el **valor total** del IVA.
   `Pedido` y `Compra` no guardan el total: se calcula (subtotal + IVA). Confirmar esta interpretación.
5. **`Pedido.id_usuario` debe aceptar NULL:** los pedidos hechos por el cliente en línea llegan sin responsable hasta que alguien los asigna.
6. **`Categoria` y `Rol` no tienen estado** (decisión del equipo): se retiran los casos de uso «Cambiar estado de categoría» y «Cambiar estado de rol».
7. **Casos de uso a actualizar:** quitar *Ventas* e *Inventario* (queda en *Pedidos* y *Productos*), unir *Estadísticas* con *Dashboard*, agregar
   «Registrar devolución» para el administrador/vendedor y el privilegio «Consultar historial» en *Clientes*. El documento de casos de uso aún dice «ThreeTech».
8. **`Permiso`** hoy solo tiene `nombre_permiso`: se usa como **módulo**. Los pares válidos módulo–privilegio se siembran en el sistema.
9. **Precio de compra:** al registrar una compra, el prototipo actualiza `Producto.precio_compra` con el último precio comprado.
10. **Autenticación:** `password` debe guardar un hash (bcrypt/argon2 en el backend), nunca texto plano.
