# Observaciones de la profesora y cómo se resolvieron

| # | Observación | Decisión | Dónde |
|---|---|---|---|
| 1 | Dashboard: gráfico de pagos mal alineado; «Lectura» sin respaldo | Alineación corregida. Se eliminó la columna «Lectura» y los textos interpretativos: **todos los números se calculan** con los datos (equivalen a las consultas SQL del documento de KPI). | `lib/dashboard.js`, `pages/admin/dashboard.jsx` |
| 2 | Roles: el Dashboard no admite todos los privilegios; «Agregar rol» no abre modal; permisos «quemados» | Cada módulo solo admite los privilegios con sentido (Dashboard = solo *Consultar*). «Nuevo rol» abre su modal. La matriz muestra **todos** los módulos (tabla `permiso`) y privilegios (tabla `privilegio`) y guarda en `rol_permiso`. | `lib/db.js`, `pages/admin/configuracion.jsx` |
| 3 | Categorías: «última actualización» no está en la BD; el estado de categoría apagaría todos los productos | Se **quitó el estado** de `categoria` (solo `id_categoria`, `nombre`); el estado vive en `producto`. CRUD simple con «Eliminar» solo si no tiene productos. | `pages/admin/categorias.jsx` |
| 4 | Productos: ¿cuántas fotos?; filtro «más recientes» sin campo | La galería admite **varias fotos** (`galeria_fotos`) con botón de subir. Se quitó «más recientes»: se ordena por nombre, precio o existencia (campos reales). | `pages/admin/productos.jsx` |
| 5 | Inventario no es un módulo; «Editar» no tiene lógica | Se eliminó el módulo. El stock está en *Productos* (existencia, mínimo, máximo, alerta calculada). La existencia es **solo lectura**: cambia por compras, pedidos y devoluciones. | `lib/db.js` (`moverStock`) |
| 6 | Proveedores: el detalle muestra menos que el listado; estado que no existe en modales | Listado, detalle y formulario usan **los mismos campos** de la tabla `proveedor` (incluye estado y *Cambiar estado*). | `pages/admin/proveedores.jsx` |
| 7 | Compras: se llama «Compras»; debe ser maestro/detalle | Rehecho como **maestro/detalle** (encabezado + CRUD de ítems). | `pages/admin/compras.jsx` |
| 8–9 | Ventas y Pedidos: duplicados; M/D | Se eliminó *Ventas*: una venta es un **pedido** En proceso/Entregado. Pedidos es **maestro/detalle** y cubre la venta en mostrador. | `pages/admin/pedidos.jsx` |
| 10 | Clientes: nombre del módulo; campos incoherentes; «más recientes»; historial es un privilegio | Módulo «Clientes». Listado/detalle/formulario con los campos de `cliente`. Se quitó «más recientes». **«Consultar historial»** es un privilegio en `privilegio`/`rol_permiso`. | `pages/admin/clientes.jsx` |
| 11 | Devoluciones: no permite crear; «garantía» no existe | Se puede **registrar** (pedido Entregado → producto → cantidad ≤ lo comprado → motivo). Se quitó «garantía». Flujo de estados y reingreso de stock. | `pages/admin/devoluciones.jsx` |
| 12 | Usuarios: nombre del módulo; rol como lista; contraseña | Módulo «Usuarios»; el **rol es un `select`** (FK); se pide contraseña (cifrada) y el login la valida contra la tabla. | `pages/admin/usuarios.jsx`, `lib/auth.js` |
| 13 | Estadísticas = Dashboard | Un solo Dashboard con botón **«Personalizar»** para elegir los bloques. | `pages/admin/dashboard.jsx` |
| — | No me deja registrarme ni entrar al rol administrador | Registro e ingreso para los tres perfiles con validaciones; las cuentas internas se activan desde *Usuarios*. | `pages/store/acceso.jsx` |
| — | Corazón (favoritos), Ofertas, «Nuevo», código promocional | **Se quitaron**: no existen en la base de datos. Si se desean, requieren tabla/campos nuevos (p. ej. `descuento` en producto, tabla `favorito`). | — |
