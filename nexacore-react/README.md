# NexaCore – Tienda virtual y ERP (prototipo funcional)

Aplicación web de **NexaCore** (tienda de accesorios tecnológicos + panel administrativo) hecha con
**React + JavaScript (Vite)**, íconos de **Bootstrap Icons** y el diseño de Figma en CSS.

Los datos viven en **PostgreSQL** y se leen y modifican a través de la API **nexacore-api** (Node.js + Express),
que está en la carpeta vecina `../nexacore-api`. `src/lib/db.js` es la capa que habla con la API.

---

## 1. Cómo ejecutarlo (Windows)

1. Instala **Node.js 22 LTS** (https://nodejs.org) y **PostgreSQL 17**. Comprueba con `node -v`.
2. Levanta la API (primera vez: instala, crea la BD y carga los datos de ejemplo):

```
cd ../nexacore-api
npm.cmd install
npm.cmd run setup
npm.cmd run dev
```

   La API queda en **http://localhost:3000/api** (revisa los datos `DB_*` del `.env` de la API).
3. En otra terminal, en esta carpeta, instala las dependencias (solo la primera vez) e inicia el frontend:

```
npm.cmd install
npm.cmd run dev
```

Se abre en **http://localhost:5173**. Vite redirige `/api` y `/uploads` a la API (ver `vite.config.js`). (Si usas el Símbolo del sistema o macOS/Linux, `npm install` y `npm run dev` funcionan igual.
En PowerShell, `npm.cmd` evita el error de "ejecución de scripts deshabilitada".)

Versión de producción: `npm.cmd run build` y `npm.cmd run preview`.

## 2. Cuentas de prueba

Las crea `npm run setup` (o `npm run seed:demo`) en la API:

| Perfil | Correo | Contraseña |
|---|---|---|
| Cliente | `cliente@nexacore.co` | `Cliente2026*` |
| Vendedor | `carlos@nexacore.co` | `Vendedor2026*` |
| Administrador | `admin@nexacore.co` | `Admin2026*` (en local, si `.env` no define `ADMIN_PASSWORD`) |

En **Render** la contraseña del Administrador es el valor de `ADMIN_PASSWORD` del servicio (*Environment*), definido al crear el Blueprint.

En la pantalla de ingreso se elige el perfil (**Cliente / Vendedor / Administrador**). Cualquiera puede **registrarse**:

- **Cliente:** la cuenta queda activa y entra a la tienda.
- **Vendedor / Administrador:** la cuenta queda **inactiva** hasta que un Administrador la active en el módulo *Usuarios*.

Validaciones del registro y del login (como el ejercicio de clase): campos vacíos, correo válido, contraseña de **10 a 20
caracteres, sin espacios y con al menos un carácter especial**, confirmación de contraseña, y mensajes de
«no has sido registrado» o «datos incorrectos». Las contraseñas se guardan como **hash** (SHA-256), nunca en texto plano.

## 3. Módulos y permisos

| Perfil | Qué ve |
|---|---|
| Cliente | Tienda, carrito, pago, y **Mi cuenta** (datos, pedidos, seguimiento, historial de compras, devoluciones). |
| Vendedor | Dashboard (bloques permitidos), Productos (consulta), Pedidos (registrar y cambiar estado), Clientes (registrar, editar, historial), Devoluciones (registrar). |
| Administrador | Todo: Dashboard, Categorías, Productos, Proveedores, Compras, Pedidos, Clientes, Devoluciones, Usuarios, Configuración (roles y permisos). |

El menú y los botones **salen de las tablas `rol_permiso`, `permiso` y `privilegio`**: en *Configuración → Roles y permisos* se
puede crear un rol y marcar qué acciones tiene en cada módulo. «Cerrar sesión» está abajo en la barra lateral izquierda.

No existen módulos de **Inventario**, **Ventas** ni **Estadísticas**: el stock vive en *Productos*; una venta es un **pedido**
en estado *En proceso* o *Entregado*; y los reportes están en un único **Dashboard** personalizable.

## 4. Nivel de cada formulario (según el documento de procesos)

| Formulario | Nivel | Tablas |
|---|---|---|
| Categorías | 1 · Simple | `categoria` |
| Productos y fotografías | 2 · Compuesto | `producto`, `categoria`, `galeria_fotos` |
| Proveedores, Clientes, Usuarios, Roles | 2 · Compuesto | tabla principal + FKs |
| **Compras** | 3 · Maestro/Detalle | `compra` + `compra_producto` (+ `proveedor`, `producto`) |
| **Pedidos** | 3 · Maestro/Detalle | `pedido` + `detalle_pedido` (+ `cliente`, `usuario`, `estado_pedido`, `producto`) |
| Devoluciones | 2 · Compuesto | `detalle_devolucion` → `detalle_pedido` |

Reglas que aplica el sistema: la **compra suma** existencias; el **pedido resta** (no deja vender sin stock ni repetir un
producto); **cancelar** un pedido o **anular** una compra revierte el stock; **finalizar una devolución** reingresa el stock;
la existencia **nunca se edita a mano**.

## 5. Estructura

```
src/
├─ main.jsx · App.jsx            sesión, permisos y navegación (#pagina)
├─ styles.css · extra.css        diseño de Figma + estilos de las pantallas nuevas
├─ components/                   ui.jsx (botones, formularios, modal, tablas), Image.jsx
├─ lib/
│  ├─ db.js                      tablas, datos de ejemplo y reglas de negocio
│  ├─ auth.js · hash.js          inicio de sesión, permisos y hash de contraseñas
│  ├─ validators.js              validaciones de formularios
│  └─ dashboard.js               cálculo de indicadores (equivale a las consultas SQL)
└─ pages/
   ├─ store/                     tienda, acceso, Mi cuenta
   └─ admin/                     un archivo por módulo del panel
docs/                            observaciones de la profesora y ajustes sugeridos a la BD
```

## 6. Datos de ejemplo

Se crean en el primer arranque con fechas relativas a hoy. Desde *Configuración → Restablecer datos* se vuelven a generar.
Las fotos de producto son ilustraciones; para fotos reales usa *Productos → Editar → Subir fotografías* (se reducen a 800 px).

## 7. Límites del prototipo

- No hay backend ni base de datos real: los datos están en el navegador (localStorage) y se pierden si se borra el almacenamiento.
- El pago (PSE, Nequi, tarjeta) es un flujo visual; no hay pasarela real. El recuperar contraseña no envía correo.
- La seguridad de un sistema real (hash con bcrypt/argon2 en el servidor, tokens, HTTPS) requiere el backend.

## 8. Problemas frecuentes

- **`npm` no se reconoce:** reinstala Node.js y reinicia la terminal.
- **PowerShell bloquea scripts:** usa `npm.cmd`, el Símbolo del sistema, o ejecuta una vez `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.
- **Puerto ocupado:** Vite elige otro; usa la dirección que muestre la terminal.
