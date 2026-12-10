// =====================================================================
// Capa de datos del frontend, conectada a la API de NexaCore (Node + PostgreSQL).
//
// - Lectura: GET /api/estado devuelve las tablas del script de la BD que la sesión
//   puede ver (según sus permisos). Las pantallas leen esas tablas con las mismas
//   funciones de siempre (productoDe, lineasPedido, totalPedido...).
// - Escritura: cada función (guardarProducto, guardarPedido...) llama a su endpoint
//   REST; el servidor valida, mueve el stock en una transacción y luego se recargan
//   las tablas. Todas devuelven { ok, dato } o { ok:false, mensaje }.
//
// Tablas: categoria, producto, galeria_fotos, cliente, estado_pedido,
// pedido, detalle_pedido, detalle_devolucion, proveedor, compra,
// compra_producto, usuario, rol, privilegio, permiso, rol_permiso.
// =====================================================================
import { apiRequest, clearToken, getToken, setToken } from './api.js'

// ---------- Catálogos fijos ----------
export const ESTADOS_PEDIDO = [
  { id_estado_pedido: 1, nombre_estado: 'Pendiente', descripcion: 'Pedido recibido y en validación' },
  { id_estado_pedido: 2, nombre_estado: 'En proceso', descripcion: 'Pedido en preparación o despacho' },
  { id_estado_pedido: 3, nombre_estado: 'Entregado', descripcion: 'Pedido entregado al cliente' },
  { id_estado_pedido: 4, nombre_estado: 'Cancelado', descripcion: 'Pedido cancelado' },
  { id_estado_pedido: 5, nombre_estado: 'Aprobada', descripcion: 'Pago verificado; pedido aprobado para alistar' },
]
export const METODOS_PAGO_LINEA = ['PSE', 'Nequi', 'Tarjeta de crédito']
export const METODOS_PAGO = [...METODOS_PAGO_LINEA, 'Efectivo']
// Porcentaje de IVA: lo define el servidor (IVA_RATE del .env de la API). Se actualiza al cargar.
export let IVA_POR_DEFECTO = 0
export const TIPOS_DOCUMENTO = ['CC', 'CE', 'NIT', 'Pasaporte']
export const MUNICIPIOS = ['Medellín', 'Envigado', 'Itagüí', 'Sabaneta', 'Bello', 'La Estrella']

// Privilegios (acciones) y módulos (permisos) tal como los muestra la pantalla de roles.
// En la BD algunos se llaman distinto; NOMBRE_API hace la traducción en los dos sentidos.
export const PRIVILEGIOS = [
  { id_privilegio: 1, nombre_privilegio: 'Consultar', descripcion: 'Listar, buscar y ver detalle' },
  { id_privilegio: 2, nombre_privilegio: 'Registrar', descripcion: 'Crear nuevos registros' },
  { id_privilegio: 3, nombre_privilegio: 'Editar', descripcion: 'Modificar registros existentes' },
  { id_privilegio: 4, nombre_privilegio: 'Cambiar estado', descripcion: 'Activar, inactivar o cambiar el estado' },
  { id_privilegio: 5, nombre_privilegio: 'Eliminar', descripcion: 'Eliminar registros sin relaciones' },
  { id_privilegio: 6, nombre_privilegio: 'Anular', descripcion: 'Anular documentos (compras)' },
  { id_privilegio: 7, nombre_privilegio: 'Consultar historial', descripcion: 'Ver historial de transacciones del cliente' },
  { id_privilegio: 8, nombre_privilegio: 'Asignar permisos', descripcion: 'Definir los permisos de un rol' },
  { id_privilegio: 9, nombre_privilegio: 'Gestionar', descripcion: 'Validar y finalizar devoluciones' },
]
export const PERMISOS = [
  { id_permiso: 1, nombre_permiso: 'Dashboard' },
  { id_permiso: 2, nombre_permiso: 'Categorías' },
  { id_permiso: 3, nombre_permiso: 'Productos' },
  { id_permiso: 4, nombre_permiso: 'Proveedores' },
  { id_permiso: 5, nombre_permiso: 'Compras' },
  { id_permiso: 6, nombre_permiso: 'Pedidos' },
  { id_permiso: 7, nombre_permiso: 'Clientes' },
  { id_permiso: 8, nombre_permiso: 'Devoluciones' },
  { id_permiso: 9, nombre_permiso: 'Usuarios' },
  { id_permiso: 10, nombre_permiso: 'Roles y permisos' },
]
// Combinaciones válidas módulo -> privilegios
export const PRIVILEGIOS_POR_PERMISO = {
  1: [1],
  2: [1, 2, 3, 5],
  3: [1, 2, 3, 4],
  4: [1, 2, 3, 4],
  5: [1, 2, 3, 6],
  6: [1, 2, 3, 4],
  7: [1, 2, 3, 4, 7],
  8: [1, 2, 9],
  9: [1, 2, 3, 4],
  10: [1, 2, 3, 8],
}
export const ESTADOS_DEVOLUCION = ['Pendiente', 'En proceso', 'Finalizada', 'Rechazada']

// Traducción pantalla <-> BD (módulo|privilegio)
const MODULO_API = { 'Roles y permisos': 'Roles' }
const PRIVILEGIO_API = { Registrar: 'Crear', 'Consultar historial': 'Historial de compras' }
const parAPI = (modulo, privilegio) => {
  if (modulo === 'Devoluciones' && privilegio === 'Gestionar') return ['Devoluciones', 'Cambiar estado']
  if (modulo === 'Roles y permisos' && privilegio === 'Asignar permisos') return ['Roles', 'Editar']
  return [MODULO_API[modulo] || modulo, PRIVILEGIO_API[privilegio] || privilegio]
}
// Un par de la BD puede equivaler a varios de la pantalla (Roles|Editar = Editar + Asignar permisos)
function paresPantalla(modulo, privilegio) {
  const m = modulo === 'Roles' ? 'Roles y permisos' : modulo
  if (modulo === 'Devoluciones' && privilegio === 'Cambiar estado') return [[m, 'Gestionar']]
  if (modulo === 'Roles' && privilegio === 'Editar') return [[m, 'Editar'], [m, 'Asignar permisos']]
  const p = { Crear: 'Registrar', 'Historial de compras': 'Consultar historial' }[privilegio] || privilegio
  return [[m, p]]
}

// ---------- Utilidades ----------
export const nombreCompleto = (p) =>
  p ? [p.primer_nombre, p.segundo_nombre, p.primer_apellido, p.segundo_apellido].filter(Boolean).join(' ') : ''
export const codigoPedido = (id) => `#NX-${1000 + id}`
export const codigoCompra = (id) => `CP-${1000 + id}`

// Cálculo de totales de un documento maestro/detalle.
// iva_producto es el PORCENTAJE de IVA de cada línea (ej: 19).
export function totales(lineas) {
  let subtotal = 0
  let iva = 0
  for (const l of lineas) {
    const base = Number(l.cantidad) * Number(l.precio_unitario)
    subtotal += base
    iva += (base * Number(l.iva_producto ?? 0)) / 100
  }
  return { subtotal: Math.round(subtotal), iva: Math.round(iva), total: Math.round(subtotal + iva) }
}

// ---------- Estado (tablas recibidas de la API) y suscripción ----------
const TABLAS = ['categoria', 'producto', 'galeria_fotos', 'cliente', 'estado_pedido', 'pedido', 'detalle_pedido', 'detalle_devolucion',
  'proveedor', 'compra', 'compra_producto', 'usuario', 'rol', 'privilegio', 'permiso', 'rol_permiso']
const vacio = () => ({
  ...Object.fromEntries(TABLAS.map((t) => [t, []])),
  estado_pedido: ESTADOS_PEDIDO, privilegio: PRIVILEGIOS, permiso: PERMISOS,
  cargado: false, error: '', kind: null,
})

let estado = vacio()
const oyentes = new Set()
const publicar = (nuevo) => {
  estado = nuevo
  oyentes.forEach((fn) => fn())
}
export const suscribir = (fn) => {
  oyentes.add(fn)
  return () => oyentes.delete(fn)
}
export const obtenerEstado = () => estado

// En la BD iva_producto es el VALOR del IVA de la línea; la pantalla trabaja con el porcentaje.
const conPorcentaje = (l) => {
  const base = Number(l.cantidad) * Number(l.precio_unitario)
  return { ...l, iva_producto: base ? Math.round((Number(l.iva_producto || 0) / base) * 10000) / 100 : 0 }
}

function adaptar(api) {
  IVA_POR_DEFECTO = Math.round(Number(api.iva || 0) * 10000) / 100
  // rol_permiso llega con los ids de la BD; se traduce a los ids de PERMISOS/PRIVILEGIOS de la pantalla
  const modulo = Object.fromEntries(api.permiso.map((p) => [p.id_permiso, p.nombre_permiso]))
  const privilegio = Object.fromEntries(api.privilegio.map((p) => [p.id_privilegio, p.nombre_privilegio]))
  const idPermiso = Object.fromEntries(PERMISOS.map((p) => [p.nombre_permiso, p.id_permiso]))
  const idPrivilegio = Object.fromEntries(PRIVILEGIOS.map((p) => [p.nombre_privilegio, p.id_privilegio]))
  const rol_permiso = []
  for (const rp of api.rol_permiso) {
    for (const [m, p] of paresPantalla(modulo[rp.id_permiso], privilegio[rp.id_privilegio])) {
      if (idPermiso[m] && idPrivilegio[p]) rol_permiso.push({ id_rol: rp.id_rol, id_permiso: idPermiso[m], id_privilegio: idPrivilegio[p] })
    }
  }
  return {
    ...vacio(),
    ...Object.fromEntries(TABLAS.map((t) => [t, api[t] ?? []])),
    estado_pedido: api.estado_pedido?.length ? api.estado_pedido : ESTADOS_PEDIDO,
    detalle_pedido: api.detalle_pedido.map(conPorcentaje),
    compra_producto: api.compra_producto.map(conPorcentaje),
    permiso: PERMISOS,
    privilegio: PRIVILEGIOS,
    rol_permiso,
    kind: api.kind,
    cargado: true,
    error: '',
  }
}

// Vuelve a leer todas las tablas visibles para la sesión actual.
export async function recargar() {
  try {
    const api = await apiRequest('/estado')
    publicar(adaptar(api))
  } catch (error) {
    publicar({ ...estado, cargado: estado.cargado, error: error.message || 'No se pudo conectar con la API.' })
  }
  return estado
}

// Envuelve una llamada a la API: si sale bien recarga las tablas; si falla devuelve el mensaje del servidor.
async function operacion(fn) {
  try {
    const dato = await fn()
    await recargar()
    return { ok: true, dato }
  } catch (error) {
    if (!getToken()) await recargar() // sesión vencida: las tablas vuelven a lo público
    return { ok: false, mensaje: error.message || 'No se pudo completar la operación.' }
  }
}

// ---------- Sesión ----------
export async function iniciarSesionAPI(correo, password) {
  return apiRequest('/auth/login', { method: 'POST', body: { email: correo.trim().toLowerCase(), password } })
}
export async function abrirSesion(token) {
  setToken(token)
  await recargar()
}
export async function cerrarSesionAPI() {
  clearToken()
  await recargar()
}

// ---------- Consultas (funciones puras sobre el estado) ----------
export const buscarPorId = (tabla, campo, id) => tabla.find((r) => r[campo] === id)
export const productoDe = (s, id) => buscarPorId(s.producto, 'id_producto', id)
export const categoriaDe = (s, id) => buscarPorId(s.categoria, 'id_categoria', id)
export const clienteDe = (s, id) => buscarPorId(s.cliente, 'id_cliente', id)
export const estadoPedidoDe = (s, id) => buscarPorId(s.estado_pedido, 'id_estado_pedido', id)
export const lineasPedido = (s, id) => s.detalle_pedido.filter((d) => d.id_pedido === id)
export const lineasCompra = (s, id) => s.compra_producto.filter((d) => d.id_compra === id)
// Las imágenes de `public/Products` son archivos estáticos de Vite. Resolverlas
// por nombre permite mostrar la foto aunque la galería apunte a otra ruta.
const IMAGENES_PRODUCTO = [
  ['audifonosinalambricosnexacorepro', 'Audifonos_inalambricos_NexaCore_Pro.png'],
  ['audifonosdiademasinalambricos', 'Audifonos_de_diademas_inalambricos.png'],
  ['audifonosbluetoothTWS', 'Audifonos_Bluetooth_TWS.png'],
  ['audifonosconcablejack35mm', 'Audifonos_con_cable_jack_3_5_mm.png'],
  ['audifonosinalambricosTWS', 'Audifonos_inalambricos_TWS.png'],
  ['bateriaexterna10000mAh', 'Bateria_externa_10000_mAh.png'],
  ['bateriaexterna20000mAh', 'Bateria_externa_20000_mAh.png'],
  ['bateriaexternaportatil', 'Bateria_externa_portatil.png'],
  ['cablelightning1m', 'Cable_Lightning_1_m.png'],
  ['cableusbcausbc1m', 'Cable_USB_C_a_USB_C_1_m.png'],
  ['cargadorrapido20wusbc', 'Cargador_de_pared_USB_C_con_cable_USB_C.png'],
  ['cargadorinalambrico15w', 'Cargador_inalambrico_15W.png'],
  ['hubusbc6en1', 'Hub USB-C 6 en 1.jpeg'],
  ['mouseinalambricoergonomico', 'Mouse inalambrico_ergonomico.jpeg'],
  ['parlantebluetoothportatil', 'Parlante Bluetooth portatil.jpeg'],
  ['tecladomecanicocompacto', 'Teclado_mecanico_compacto.png'],
]
const normalizarNombreImagen = (valor = '') => valor
  .normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9]/g, '')
const MAPEO_IMAGENES_PRODUCTO = [
  ['audifonosinalambricosnexacorepro', 'Audifonos_inalambricos_NexaCore_Pro.png'],
  ['audifonosdediadema', 'Audifonos_de_diademas_inalambricos.png'],
  ['cargadorrapido', 'Cargador_de_pared_USB_C_con_cable_USB_C.png'],
  ['bateriaexterna10000', 'Bateria_externa_10000_mAh.png'],
  ['mouseinalambricoergonomico', 'Mouse inalambrico_ergonomico.jpeg'],
  ['audifonosbluetooth', 'Audifonos_Bluetooth_TWS.png'],
  ['cableusbc', 'Cable_USB_C_a_USB_C_1_m.png'],
  ['cablelightning', 'Cable_Lightning_1_m.png'],
  ['audifonosconcablejack', 'Audifonos_con_cable_jack_3_5_mm.png'],
  ['tecladomecanicocompacto', 'Teclado_mecanico_compacto.png'],
  ['bateriaexterna20000', 'Bateria_externa_20000_mAh.png'],
  ['cargadorinalambrico15w', 'Cargador_inalambrico_15W.png'],
]
export const imagenArchivoProducto = (producto) => {
  if (!producto) return ''
  const nombre = normalizarNombreImagen(producto.nombre)
  const mapeo = MAPEO_IMAGENES_PRODUCTO.find(([alias]) => nombre.includes(alias))
  if (mapeo) return `/Products/${mapeo[1]}`
  const imagen = IMAGENES_PRODUCTO.find(([alias]) => nombre.includes(normalizarNombreImagen(alias)))
  return imagen ? `/Products/${imagen[1]}` : ''
}

// Fotos de la galería (tabla galeria_fotos). Las subidas a la API se sirven en /uploads.
export const fotosProducto = (s, id) => s.galeria_fotos.filter((f) => f.id_producto === id)
export const totalPedido = (s, id) => totales(lineasPedido(s, id))
export const totalCompra = (s, id) => totales(lineasCompra(s, id))
export const imagenPrincipal = (s, id) => fotosProducto(s, id)[0]?.url_imagen || imagenArchivoProducto(productoDe(s, id))
export const nivelStock = (p) =>
  p.existencia_actual <= 0 ? 'Agotado' : p.existencia_actual <= p.stock_min ? 'Stock bajo' : 'Normal'

export function permisosDelRol(s, id_rol) {
  const conjunto = new Set()
  for (const rp of s.rol_permiso) {
    if (rp.id_rol !== id_rol) continue
    const permiso = buscarPorId(s.permiso, 'id_permiso', rp.id_permiso)
    const privilegio = buscarPorId(s.privilegio, 'id_privilegio', rp.id_privilegio)
    if (permiso && privilegio) conjunto.add(`${permiso.nombre_permiso}|${privilegio.nombre_privilegio}`)
  }
  return conjunto
}

const t = (v) => String(v ?? '').trim()

// ---------- Categorías (formulario Simple, nivel 1) ----------
export const guardarCategoria = (datos) =>
  operacion(async () => {
    const body = { nombre: t(datos.nombre) }
    const r = datos.id_categoria
      ? await apiRequest(`/categorias/${datos.id_categoria}`, { method: 'PUT', body })
      : await apiRequest('/categorias', { method: 'POST', body })
    return r.id_categoria
  })
export const eliminarCategoria = (id) => operacion(() => apiRequest(`/categorias/${id}`, { method: 'DELETE' }))

// ---------- Productos y fotografías (formulario Compuesto, nivel 2) ----------
// La existencia_actual NO se edita: la modifican las compras (+), los pedidos (-) y las devoluciones (+).
async function dataUrlABlob(url) {
  return (await fetch(url)).blob()
}
async function subirFoto(id_producto, foto, nombre) {
  const blob = await dataUrlABlob(foto.url_imagen)
  const ext = (blob.type.split('/')[1] || 'jpg').replace('jpeg', 'jpg')
  const form = new FormData()
  form.append('foto', blob, `foto.${ext}`)
  form.append('texto_alternativo', foto.texto_alternativo || nombre)
  return apiRequest(`/productos/${id_producto}/fotos`, { method: 'POST', body: form })
}
export const guardarProducto = (datos, fotos = []) =>
  operacion(async () => {
    const actual = datos.id_producto ? productoDe(estado, datos.id_producto) : null
    const body = {
      id_categoria: Number(datos.id_categoria), codigo_barra: t(datos.codigo_barra), nombre: t(datos.nombre),
      descripcion: t(datos.descripcion), stock_min: Number(datos.stock_min), stock_max: Number(datos.stock_max),
      precio_compra: Number(datos.precio_compra), precio_venta: Number(datos.precio_venta), estado: actual?.estado || 'Activo',
    }
    const r = datos.id_producto
      ? await apiRequest(`/productos/${datos.id_producto}`, { method: 'PUT', body })
      : await apiRequest('/productos', { method: 'POST', body })
    for (const f of fotos) await subirFoto(r.id_producto, f, body.nombre)
    return r.id_producto
  })
export const eliminarFoto = (id) =>
  operacion(async () => {
    const foto = buscarPorId(estado.galeria_fotos, 'id_galeria_fotos', id)
    if (!foto) throw new Error('La foto ya no existe.')
    await apiRequest(`/productos/${foto.id_producto}/fotos/${id}`, { method: 'DELETE' })
  })
export const cambiarEstadoProducto = (id) =>
  operacion(() => apiRequest(`/productos/${id}/estado`, { method: 'PATCH', body: { estado: productoDe(estado, id)?.estado === 'Activo' ? 'Inactivo' : 'Activo' } }))

// ---------- Proveedores ----------
export const guardarProveedor = (datos) =>
  operacion(async () => {
    const actual = datos.id_proveedor ? buscarPorId(estado.proveedor, 'id_proveedor', datos.id_proveedor) : null
    const body = {
      tipo_persona: datos.tipo_persona, tipo_documento: datos.tipo_documento, numero_documento: t(datos.numero_documento),
      razon_social: t(datos.razon_social), telefono: t(datos.telefono), correo: t(datos.correo),
      departamento: t(datos.departamento), municipio: t(datos.municipio), direccion: t(datos.direccion), estado: actual?.estado || 'Activo',
    }
    const r = datos.id_proveedor
      ? await apiRequest(`/proveedores/${datos.id_proveedor}`, { method: 'PUT', body })
      : await apiRequest('/proveedores', { method: 'POST', body })
    return r.id_proveedor
  })
export const cambiarEstadoProveedor = (id) =>
  operacion(() => apiRequest(`/proveedores/${id}/estado`, { method: 'PATCH', body: { estado: buscarPorId(estado.proveedor, 'id_proveedor', id)?.estado === 'Activo' ? 'Inactivo' : 'Activo' } }))

// ---------- Compras (Maestro/Detalle: Compra + Compra_Producto) ----------
// Estados (los mismos del aplicativo móvil): Pendiente → En tránsito → Recibida, o Anulada.
// El stock entra solo cuando la compra queda Recibida.
export const ESTADOS_COMPRA = ['Pendiente', 'En tránsito', 'Recibida', 'Anulada']
// datos = { id_compra?, id_proveedor, fecha_compra, pendiente?, lineas:[{id_producto,cantidad,precio_unitario}] }
export const guardarCompra = (datos) =>
  operacion(async () => {
    const body = {
      pendiente: !!datos.pendiente,
      id_proveedor: Number(datos.id_proveedor),
      fecha_compra: datos.fecha_compra || new Date().toISOString(),
      items: datos.lineas.map((l) => ({ id_producto: Number(l.id_producto), cantidad: Number(l.cantidad), precio_unitario: Number(l.precio_unitario) })),
    }
    const r = datos.id_compra
      ? await apiRequest(`/compras/${datos.id_compra}`, { method: 'PUT', body })
      : await apiRequest('/compras', { method: 'POST', body })
    return r.id_compra
  })
export const anularCompra = (id, motivo) => operacion(() => apiRequest(`/compras/${id}/anular`, { method: 'POST', body: { motivo } }))
export const marcarCompraEnTransito = (id) =>
  operacion(() => apiRequest(`/compras/${id}/estado`, { method: 'PATCH', body: { estado: 'En tránsito' } }))
// items: [{ id_producto, cantidad_recibida }] — la novedad es obligatoria si algo difiere de lo pedido.
export const recepcionarCompra = (id, items, novedad) =>
  operacion(() => apiRequest(`/compras/${id}/recepcion`, { method: 'POST', body: { items, novedad } }))

// ---------- Pedidos (Maestro/Detalle: Pedido + Detalle_Pedido) ----------
// Un pedido cubre la compra en línea del cliente Y la venta en mostrador
// (la "venta" es un pedido en estado En proceso o Entregado). El precio lo pone el servidor.
// Pendiente (1) -> Aprobada (5, la usa el aplicativo móvil) -> En proceso (2) -> Entregado (3); Cancelado (4).
const TRANSICIONES = { 1: [5, 2, 4], 5: [2, 4], 2: [3, 4], 3: [], 4: [] }
export const transicionesPedido = (id_estado) => TRANSICIONES[id_estado] || []
// Camino de estados para llegar del actual al pedido, siguiendo el orden del flujo
export const ORDEN_ESTADOS = [1, 5, 2, 3]
const caminoEstados = (desde, hasta) => {
  const i = ORDEN_ESTADOS.indexOf(desde)
  const j = ORDEN_ESTADOS.indexOf(hasta)
  return i >= 0 && j > i ? ORDEN_ESTADOS.slice(i + 1, j + 1).filter((e) => e !== 5 || hasta === 5) : []
}

// datos = { id_pedido?, id_cliente, id_usuario, id_estado_pedido, direccion_envio, metodo_pago, lineas:[{id_producto,cantidad}] }
export const guardarPedido = (datos) =>
  operacion(async () => {
    const items = datos.lineas.map((l) => ({ id_producto: Number(l.id_producto), cantidad: Number(l.cantidad) }))
    const base = { direccion_envio: t(datos.direccion_envio), metodo_pago: datos.metodo_pago, items }
    if (estado.kind === 'cliente') {
      const r = await apiRequest('/tienda/pedidos', { method: 'POST', body: base })
      return r.id_pedido
    }
    const body = { ...base, id_cliente: Number(datos.id_cliente) }
    let pedido
    if (datos.id_pedido) {
      pedido = await apiRequest(`/pedidos/${datos.id_pedido}`, { method: 'PUT', body })
      const responsable = datos.id_usuario ? Number(datos.id_usuario) : null
      if ((pedido.id_usuario ?? null) !== responsable) {
        pedido = await apiRequest(`/pedidos/${pedido.id_pedido}/responsable`, { method: 'PATCH', body: { id_usuario: responsable } })
      }
    } else {
      pedido = await apiRequest('/pedidos', { method: 'POST', body: { ...body, id_usuario: datos.id_usuario ? Number(datos.id_usuario) : undefined } })
    }
    for (const e of caminoEstados(pedido.id_estado_pedido, Number(datos.id_estado_pedido || pedido.id_estado_pedido))) {
      await apiRequest(`/pedidos/${pedido.id_pedido}/estado`, { method: 'PATCH', body: { id_estado_pedido: e } })
    }
    return pedido.id_pedido
  })
export const subirComprobantePedido = (id, archivo) =>
  operacion(async () => {
    const form = new FormData()
    form.append('comprobante', archivo, archivo.name)
    const r = await apiRequest(`/tienda/mis-pedidos/${id}/comprobante`, { method: 'POST', body: form })
    return r.comprobante_pago
  })
export const cambiarEstadoPedido = (id, nuevoEstado) =>
  operacion(() => apiRequest(`/pedidos/${id}/estado`, { method: 'PATCH', body: { id_estado_pedido: nuevoEstado } }))
export const asignarResponsablePedido = (id, id_usuario) =>
  operacion(() => apiRequest(`/pedidos/${id}/responsable`, { method: 'PATCH', body: { id_usuario: id_usuario ? Number(id_usuario) : null } }))
export const cancelarMiPedido = (id) => operacion(() => apiRequest(`/tienda/mis-pedidos/${id}/cancelar`, { method: 'POST' }))

// ---------- Clientes ----------
const camposCliente = (d) => ({
  tipo_documento: d.tipo_documento, documento: t(d.documento),
  primer_nombre: t(d.primer_nombre), segundo_nombre: t(d.segundo_nombre),
  primer_apellido: t(d.primer_apellido), segundo_apellido: t(d.segundo_apellido),
  correo: t(d.correo).toLowerCase(), telefono: t(d.telefono), departamento: t(d.departamento),
  municipio: t(d.municipio), direccion: t(d.direccion),
})
export const guardarCliente = (datos) =>
  operacion(async () => {
    const body = camposCliente(datos)
    if (datos.id_cliente) {
      body.estado = clienteDe(estado, datos.id_cliente)?.estado || 'Activo'
      return (await apiRequest(`/clientes/${datos.id_cliente}`, { method: 'PUT', body })).id_cliente
    }
    return (await apiRequest('/clientes', { method: 'POST', body: { ...body, password: datos.password } })).id_cliente
  })
export const cambiarEstadoCliente = (id) =>
  operacion(() => apiRequest(`/clientes/${id}/estado`, { method: 'PATCH', body: { estado: clienteDe(estado, id)?.estado === 'Activo' ? 'Inactivo' : 'Activo' } }))

// ---------- Devoluciones ----------
export const devueltoDe = (s, id_pedido, id_producto) =>
  s.detalle_devolucion
    .filter((d) => d.id_pedido === id_pedido && d.id_producto === id_producto && d.estado !== 'Rechazada')
    .reduce((suma, d) => suma + d.cantidad, 0)

export const registrarDevolucion = ({ id_pedido, id_producto, cantidad, motivo }) =>
  operacion(async () => {
    const body = { id_pedido: Number(id_pedido), id_producto: Number(id_producto), cantidad: Number(cantidad), motivo: t(motivo) }
    const ruta = estado.kind === 'cliente' ? '/tienda/devoluciones' : '/devoluciones'
    return (await apiRequest(ruta, { method: 'POST', body })).id_detalle_devolucion
  })
// Flujo: Pendiente -> En proceso (validar) -> Finalizada (el servidor reingresa el stock) | Rechazada
export const TRANSICIONES_DEVOLUCION = { Pendiente: ['En proceso', 'Rechazada'], 'En proceso': ['Finalizada', 'Rechazada'], Finalizada: [], Rechazada: [] }
export const cambiarEstadoDevolucion = (id, nuevoEstado) =>
  operacion(() => apiRequest(`/devoluciones/${id}/estado`, { method: 'PATCH', body: { estado: nuevoEstado } }))

// ---------- Usuarios y roles ----------
export const guardarUsuario = (datos) =>
  operacion(async () => {
    const body = {
      id_rol: Number(datos.id_rol), tipo_documento: datos.tipo_documento, numero_documento: t(datos.numero_documento),
      primer_nombre: t(datos.primer_nombre), segundo_nombre: t(datos.segundo_nombre),
      primer_apellido: t(datos.primer_apellido), segundo_apellido: t(datos.segundo_apellido), correo: t(datos.correo).toLowerCase(),
    }
    if (datos.id_usuario) {
      body.estado = buscarPorId(estado.usuario, 'id_usuario', datos.id_usuario)?.estado || 'Activo' // el estado se cambia con su acción
      return (await apiRequest(`/usuarios/${datos.id_usuario}`, { method: 'PUT', body })).id_usuario
    }
    return (await apiRequest('/usuarios', { method: 'POST', body: { ...body, estado: datos.estado || 'Activo', password: datos.password } })).id_usuario
  })
export const cambiarEstadoUsuario = (id) =>
  operacion(() => apiRequest(`/usuarios/${id}/estado`, { method: 'PATCH', body: { estado: buscarPorId(estado.usuario, 'id_usuario', id)?.estado === 'Activo' ? 'Inactivo' : 'Activo' } }))
export const guardarRol = (datos) =>
  operacion(async () => {
    const body = { nombre: t(datos.nombre), descripcion: t(datos.descripcion) }
    const r = datos.id_rol
      ? await apiRequest(`/roles/${datos.id_rol}`, { method: 'PUT', body })
      : await apiRequest('/roles', { method: 'POST', body })
    return r.id_rol
  })
// pares = ['id_permiso:id_privilegio', ...]  (reemplaza los permisos del rol)
export const guardarPermisosRol = (id_rol, pares) =>
  operacion(async () => {
    if (id_rol === 1) throw new Error('El rol Administrador siempre conserva todos los permisos.')
    const lista = new Map()
    for (const par of pares) {
      const [id_permiso, id_privilegio] = par.split(':').map(Number)
      if (!PRIVILEGIOS_POR_PERMISO[id_permiso]?.includes(id_privilegio)) continue
      const [m, p] = parAPI(buscarPorId(PERMISOS, 'id_permiso', id_permiso).nombre_permiso, buscarPorId(PRIVILEGIOS, 'id_privilegio', id_privilegio).nombre_privilegio)
      lista.set(`${m}|${p}`, [m, p])
    }
    await apiRequest(`/roles/${id_rol}/permisos`, { method: 'PUT', body: { permisos: [...lista.values()] } })
  })

// ---------- Registro y cuenta del cliente ----------
// Cliente: la cuenta queda activa y abre sesión. Vendedor/Administrador: queda Inactiva hasta que un Administrador la active.
export async function registrarCuenta(tipo, f) {
  try {
    const body = {
      tipo, tipo_documento: f.tipo_documento, documento: t(f.documento),
      primer_nombre: t(f.primer_nombre), segundo_nombre: t(f.segundo_nombre),
      primer_apellido: t(f.primer_apellido), segundo_apellido: t(f.segundo_apellido),
      correo: t(f.correo).toLowerCase(), telefono: t(f.telefono), departamento: t(f.departamento),
      municipio: t(f.municipio), direccion: t(f.direccion), password: f.password, confirm_password: f.confirmar,
    }
    const r = await apiRequest('/auth/register', { method: 'POST', body })
    if (r.pendiente) return { ok: true, dato: { activo: false } }
    await abrirSesion(r.token)
    return { ok: true, dato: { id: r.session.id, activo: true } }
  } catch (error) {
    return { ok: false, mensaje: error.message }
  }
}
export const actualizarDatosCliente = (_id, datos) =>
  operacion(() => apiRequest('/tienda/mi-cuenta', {
    method: 'PUT',
    body: {
      primer_nombre: t(datos.primer_nombre), segundo_nombre: t(datos.segundo_nombre),
      primer_apellido: t(datos.primer_apellido), segundo_apellido: t(datos.segundo_apellido),
      telefono: t(datos.telefono), departamento: t(datos.departamento), municipio: t(datos.municipio), direccion: t(datos.direccion),
    },
  }))
