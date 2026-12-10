// Reglas de negocio que mueven el stock. Cada función corre dentro de una transacción (client)
// y bloquea las filas de producto (FOR UPDATE) para que dos operaciones no se pisen.
import { config } from './config.js'
import { usuarioActual } from './contexto.js'
import { ESTADO } from './permissions.js'
import { bad, iva, mergeLines, notFound, text } from './util.js'

async function lockProducts(client, ids) {
  if (!ids.length) return new Map()
  const uniqueIds = [...new Set(ids)]
  const { rows } = await client.query(
    'SELECT * FROM producto WHERE id_producto = ANY($1::int[]) ORDER BY id_producto FOR UPDATE',
    [uniqueIds],
  )
  return new Map(rows.map((p) => [p.id_producto, p]))
}

// Mueve el stock y deja el movimiento en el kárdex (Entrada si suma, Salida si resta).
async function adjust(client, id, delta, detalle, tipo = delta >= 0 ? 'Entrada' : 'Salida') {
  if (!delta) return
  await client.query(
    'UPDATE producto SET existencia_actual = existencia_actual + $1 WHERE id_producto = $2',
    [delta, id],
  )
  await registrarMovimiento(client, id, tipo, delta, detalle)
}

export const registrarMovimiento = (client, id_producto, tipo, cantidad, detalle) =>
  client.query(
    'INSERT INTO movimiento_inventario (id_producto, tipo, cantidad, detalle, id_usuario) VALUES ($1, $2, $3, $4, $5)',
    [id_producto, tipo, cantidad, String(detalle ?? '').slice(0, 150), usuarioActual()],
  )

// Historial de cambios de estado de pedidos y compras (fecha, responsable y motivo).
export const registrarEstado = (client, entidad, id, estado, detalle = null) =>
  client.query(
    'INSERT INTO historial_estado (entidad, id_registro, estado, id_usuario, detalle) VALUES ($1, $2, $3, $4, $5)',
    [entidad, id, estado, usuarioActual(), detalle ? String(detalle).slice(0, 255) : null],
  )

const nombreEstado = async (client, id) =>
  (await client.query('SELECT nombre_estado FROM estado_pedido WHERE id_estado_pedido = $1', [id])).rows[0]?.nombre_estado ?? String(id)

/* ------------------------------ Pedidos ------------------------------ */

// Valida el stock y lo descuenta; el precio SIEMPRE sale de producto.precio_venta (no se confía en el cliente).
// descontar = false: solo valida (pedido de la tienda virtual que espera la aprobación del administrador).
async function salidaPedido(client, items, detalle, descontar = true) {
  const prods = await lockProducts(client, items.map((i) => i.id_producto))
  const lines = items.map((i) => {
    const p = prods.get(i.id_producto)
    if (!p) throw bad('Hay un producto que no existe.')
    if (p.estado !== 'Activo') throw bad(`${p.nombre} está inactivo y no se puede vender.`)
    if (p.existencia_actual < i.cantidad) {
      throw bad(`Stock insuficiente de ${p.nombre}: quedan ${p.existencia_actual} unidades.`)
    }
    return { id_producto: p.id_producto, cantidad: i.cantidad, precio_unitario: p.precio_venta }
  })
  if (descontar) for (const l of lines) await adjust(client, l.id_producto, -l.cantidad, detalle)
  return lines
}

// Descuenta el stock de un pedido que aún no lo había hecho (pedido web al aprobarse).
async function descontarStockPedido(client, pedido) {
  const { rows: det } = await client.query(
    'SELECT id_producto, cantidad FROM detalle_pedido WHERE id_pedido = $1 ORDER BY id_producto',
    [pedido.id_pedido],
  )
  await salidaPedido(client, det, `Pedido #${pedido.id_pedido} (aprobado)`)
  await client.query('UPDATE pedido SET stock_descontado = TRUE WHERE id_pedido = $1', [pedido.id_pedido])
}

async function insertarDetallePedido(client, id_pedido, lines) {
  let total = 0
  for (const l of lines) {
    const ivaLinea = iva(l.cantidad, l.precio_unitario)
    total += ivaLinea
    await client.query(
      'INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario, iva_producto) VALUES ($1, $2, $3, $4, $5)',
      [id_pedido, l.id_producto, l.cantidad, l.precio_unitario, ivaLinea],
    )
  }
  await client.query('UPDATE pedido SET iva = $1 WHERE id_pedido = $2', [total, id_pedido])
}

async function validarClienteActivo(client, id_cliente) {
  const { rows } = await client.query('SELECT estado FROM cliente WHERE id_cliente = $1', [id_cliente])
  const c = rows[0]
  if (!c) throw bad('Selecciona un cliente.')
  if (c.estado !== 'Activo') throw bad('El cliente está inactivo.')
}

function datosPedido(data) {
  const direccion_envio = text(data.direccion_envio)
  const metodo_pago = text(data.metodo_pago)
  if (!direccion_envio) throw bad('La dirección de envío es obligatoria.')
  if (!metodo_pago) throw bad('Selecciona el método de pago.')
  return {
    direccion_envio,
    metodo_pago,
    departamento: text(data.departamento).slice(0, 50) || null,
    municipio: text(data.municipio).slice(0, 50) || null,
    items: mergeLines(data.items),
  }
}

// origen: 'Tienda virtual' (cliente en la web), 'App móvil' (punto de venta) o 'Panel web' (personal en la web).
// Los pedidos de la tienda virtual NO descuentan el stock al registrarse: lo hacen cuando el administrador
// los aprueba (Aprobada o En proceso). Mientras tanto solo se valida que haya unidades.
export async function crearPedido(client, { id_cliente, id_usuario, origen = 'Panel web', ...data }) {
  const { direccion_envio, metodo_pago, departamento, municipio, items } = datosPedido(data)
  await validarClienteActivo(client, id_cliente)
  const descontar = origen !== 'Tienda virtual'
  const { rows } = await client.query(
    `INSERT INTO pedido (id_estado_pedido, id_cliente, id_usuario, fecha_pedido, direccion_envio, metodo_pago, iva,
                         origen, departamento, municipio, stock_descontado)
     VALUES ($1, $2, $3, NOW(), $4, $5, 0, $6, $7, $8, $9)
     RETURNING id_pedido`,
    [ESTADO.PENDIENTE, id_cliente, id_usuario ?? null, direccion_envio, metodo_pago, origen, departamento, municipio, descontar],
  )
  const id_pedido = rows[0].id_pedido
  const lines = await salidaPedido(client, items, `Pedido #${id_pedido}`, descontar)
  await insertarDetallePedido(client, id_pedido, lines)
  await registrarEstado(client, 'pedido', id_pedido, 'Pendiente', `Registrado desde ${origen}`)
  return id_pedido
}

export async function actualizarPedido(client, id_pedido, data) {
  const { rows } = await client.query('SELECT * FROM pedido WHERE id_pedido = $1 FOR UPDATE', [id_pedido])
  const pedido = rows[0]
  if (!pedido) throw notFound('El pedido no existe.')
  if (pedido.id_estado_pedido !== ESTADO.PENDIENTE) {
    throw bad('Solo se puede editar un pedido en estado Pendiente.')
  }
  const { direccion_envio, metodo_pago, departamento, municipio, items } = datosPedido(data)
  const id_cliente = data.id_cliente ?? pedido.id_cliente
  await validarClienteActivo(client, id_cliente)

  // Se libera el stock anterior (si ya se había descontado) y luego se valida/aplica el nuevo detalle
  const descontado = pedido.stock_descontado !== false
  const { rows: old } = await client.query(
    'SELECT id_producto, cantidad FROM detalle_pedido WHERE id_pedido = $1 ORDER BY id_producto',
    [id_pedido],
  )
  if (descontado) {
    if (old.length) await lockProducts(client, old.map((o) => o.id_producto))
    for (const o of old) await adjust(client, o.id_producto, o.cantidad, `Edición pedido #${id_pedido}`)
  }
  await client.query('DELETE FROM detalle_pedido WHERE id_pedido = $1', [id_pedido])

  const lines = await salidaPedido(client, items, `Pedido #${id_pedido}`, descontado)
  await client.query(
    `UPDATE pedido SET id_cliente = $1, direccion_envio = $2, metodo_pago = $3,
            departamento = COALESCE($4, departamento), municipio = COALESCE($5, municipio)
      WHERE id_pedido = $6`,
    [id_cliente, direccion_envio, metodo_pago, departamento, municipio, id_pedido],
  )
  await insertarDetallePedido(client, id_pedido, lines)
}

// Pendiente → Aprobada → En proceso → Entregado. Desde Pendiente se puede saltar a En proceso (flujo de la web).
const TRANSICIONES = {
  [ESTADO.PENDIENTE]: [ESTADO.APROBADA, ESTADO.EN_PROCESO, ESTADO.CANCELADO],
  [ESTADO.APROBADA]: [ESTADO.EN_PROCESO, ESTADO.CANCELADO],
  [ESTADO.EN_PROCESO]: [ESTADO.ENTREGADO, ESTADO.CANCELADO],
  [ESTADO.ENTREGADO]: [],
  [ESTADO.CANCELADO]: [],
}

export async function cambiarEstadoPedido(client, id_pedido, nuevo, { soloCliente, motivo } = {}) {
  const { rows } = await client.query('SELECT * FROM pedido WHERE id_pedido = $1 FOR UPDATE', [id_pedido])
  const pedido = rows[0]
  if (!pedido || (soloCliente && pedido.id_cliente !== soloCliente)) {
    throw notFound('El pedido no existe.')
  }
  if (!TRANSICIONES[pedido.id_estado_pedido]?.includes(nuevo)) {
    throw bad('Ese cambio de estado no está permitido para el pedido.')
  }
  const descontado = pedido.stock_descontado !== false
  // Al aprobar (o pasar a En proceso) un pedido de la tienda se descuenta su stock; si ya no alcanza, no se aprueba.
  if (nuevo !== ESTADO.CANCELADO && !descontado) await descontarStockPedido(client, pedido)
  if (nuevo === ESTADO.CANCELADO && descontado) {
    const { rows: det } = await client.query(
      'SELECT id_producto, cantidad FROM detalle_pedido WHERE id_pedido = $1 ORDER BY id_producto',
      [id_pedido],
    )
    if (det.length) await lockProducts(client, det.map((d) => d.id_producto))
    for (const d of det) await adjust(client, d.id_producto, d.cantidad, `Anulación pedido #${id_pedido}`) // revierte el stock
  }
  const razon = nuevo === ESTADO.CANCELADO ? text(motivo).slice(0, 255) || null : null
  await client.query(
    `UPDATE pedido SET id_estado_pedido = $1, fecha_entrega = $2,
            motivo_anulacion = COALESCE($3, motivo_anulacion)
      WHERE id_pedido = $4`,
    [nuevo, nuevo === ESTADO.ENTREGADO ? new Date() : pedido.fecha_entrega, razon, id_pedido],
  )
  await registrarEstado(client, 'pedido', id_pedido, await nombreEstado(client, nuevo), razon)
}

/* ------------------------------ Compras ------------------------------ */

async function datosCompra(client, data) {
  const items = mergeLines(data.items)
  if (items.some((i) => i.precio_unitario === undefined)) {
    throw bad('Cada ítem de la compra necesita su precio unitario.')
  }
  const fecha = new Date(data.fecha_compra?.length === 10 ? `${data.fecha_compra}T12:00:00` : data.fecha_compra)
  if (Number.isNaN(fecha.getTime())) throw bad('La fecha de compra es obligatoria.')
  const { rows } = await client.query('SELECT estado FROM proveedor WHERE id_proveedor = $1', [data.id_proveedor])
  const prov = rows[0]
  if (!prov) throw bad('Selecciona un proveedor.')
  if (prov.estado !== 'Activo') throw bad('El proveedor está inactivo.')
  return { items, fecha }
}

// conStock = false: compra Pendiente (orden al proveedor); el stock entra al recepcionarla.
async function entradaCompra(client, id_compra, items, conStock = true) {
  const prods = await lockProducts(client, items.map((i) => i.id_producto))
  let total = 0
  for (const i of items) {
    if (!prods.has(i.id_producto)) throw bad('Hay un producto que no existe.')
    if (!conStock && !(i.precio_unitario > 0)) throw bad('El precio unitario debe ser mayor a cero.')
    const ivaLinea = i.iva_pct === undefined
      ? iva(i.cantidad, i.precio_unitario)
      : Math.round(i.cantidad * i.precio_unitario * i.iva_pct * 100) / 100
    total += ivaLinea
    if (conStock) {
      await adjust(client, i.id_producto, i.cantidad, `Compra #${id_compra}`)
      // El último precio de compra queda como precio de compra del producto.
      await client.query('UPDATE producto SET precio_compra = $1 WHERE id_producto = $2', [i.precio_unitario, i.id_producto])
    }
    await client.query(
      'INSERT INTO compra_producto (id_compra, id_producto, cantidad, precio_unitario, iva_producto, cantidad_recibida) VALUES ($1, $2, $3, $4, $5, $6)',
      [id_compra, i.id_producto, i.cantidad, i.precio_unitario, ivaLinea, conStock ? i.cantidad : null],
    )
  }
  await client.query('UPDATE compra SET iva = $1 WHERE id_compra = $2', [total, id_compra])
}

async function revertirCompra(client, id_compra, detalle) {
  const { rows: det } = await client.query(
    'SELECT id_producto, COALESCE(cantidad_recibida, cantidad) AS cantidad FROM compra_producto WHERE id_compra = $1 ORDER BY id_producto',
    [id_compra],
  )
  if (!det.length) return
  const prods = await lockProducts(client, det.map((d) => d.id_producto))
  for (const d of det) {
    const p = prods.get(d.id_producto)
    if (p.existencia_actual < d.cantidad) {
      throw bad(`No se puede revertir: ${p.nombre} ya tiene movimientos y solo quedan ${p.existencia_actual} unidades.`)
    }
  }
  for (const d of det) await adjust(client, d.id_producto, -d.cantidad, detalle)
}

// Estados (iguales en la web y en el móvil): Pendiente → En tránsito → Recibida, o Anulada.
// data.pendiente = true: la compra nace Pendiente (orden al proveedor) y el stock entra al recepcionarla.
// Sin esa marca se registra ya recibida: estado Recibida y el stock entra de una vez.
export async function crearCompra(client, data) {
  const { items, fecha } = await datosCompra(client, data)
  const estado = data.pendiente ? 'Pendiente' : 'Recibida'
  const { rows } = await client.query(
    `INSERT INTO compra (id_proveedor, fecha_compra, iva, estado, fecha_recepcion)
     VALUES ($1, $2, 0, $3, ${estado === 'Recibida' ? 'NOW()' : 'NULL'}) RETURNING id_compra`,
    [data.id_proveedor, fecha, estado],
  )
  const id_compra = rows[0].id_compra
  await entradaCompra(client, id_compra, items, estado === 'Recibida')
  await registrarEstado(client, 'compra', id_compra, estado)
  return id_compra
}

export async function actualizarCompra(client, id_compra, data) {
  const { rows } = await client.query('SELECT * FROM compra WHERE id_compra = $1 FOR UPDATE', [id_compra])
  const compra = rows[0]
  if (!compra) throw notFound('La compra no existe.')
  if (!['Recibida', 'Pendiente'].includes(compra.estado)) {
    throw bad(`Una compra ${compra.estado === 'Anulada' ? 'anulada' : 'en tránsito'} no se puede editar.`)
  }
  const conStock = compra.estado === 'Recibida'
  const { items, fecha } = await datosCompra(client, data)
  if (conStock) await revertirCompra(client, id_compra, `Edición compra #${id_compra}`)
  await client.query('DELETE FROM compra_producto WHERE id_compra = $1', [id_compra])
  await client.query(
    'UPDATE compra SET id_proveedor = $1, fecha_compra = $2 WHERE id_compra = $3',
    [data.id_proveedor, fecha, id_compra],
  )
  await entradaCompra(client, id_compra, items, conStock)
}

// Pendiente → En tránsito (el proveedor despachó la mercancía).
export async function cambiarEstadoCompra(client, id_compra, estado) {
  const { rows } = await client.query('SELECT * FROM compra WHERE id_compra = $1 FOR UPDATE', [id_compra])
  const compra = rows[0]
  if (!compra) throw notFound('La compra no existe.')
  if (estado !== 'En tránsito' || compra.estado !== 'Pendiente') {
    throw bad('Solo una compra Pendiente puede pasar a En tránsito. Para recibirla usa la recepción de mercancía.')
  }
  await client.query('UPDATE compra SET estado = $1 WHERE id_compra = $2', [estado, id_compra])
  await registrarEstado(client, 'compra', id_compra, estado)
}

// Recepción de mercancía: entra al stock lo recibido (puede diferir de lo pedido) y la compra queda Recibida.
// items: [{ id_producto, cantidad_recibida }]  (si un producto no llega en items, se asume lo pedido)
export async function recepcionarCompra(client, id_compra, { items = [], novedad } = {}) {
  const { rows } = await client.query('SELECT * FROM compra WHERE id_compra = $1 FOR UPDATE', [id_compra])
  const compra = rows[0]
  if (!compra) throw notFound('La compra no existe.')
  if (!['Pendiente', 'En tránsito'].includes(compra.estado)) {
    throw bad(compra.estado === 'Anulada' ? 'Una compra anulada no se puede recepcionar.' : 'Las existencias de esta compra ya se cargaron.')
  }
  const { rows: det } = await client.query('SELECT * FROM compra_producto WHERE id_compra = $1 ORDER BY id_producto', [id_compra])
  const recibidas = new Map((Array.isArray(items) ? items : []).map((i) => [Number(i?.id_producto), Number(i?.cantidad_recibida)]))
  await lockProducts(client, det.map((d) => d.id_producto))
  let diferencias = 0
  for (const d of det) {
    const r = recibidas.has(d.id_producto) ? recibidas.get(d.id_producto) : d.cantidad
    if (!Number.isInteger(r) || r < 0) throw bad('Las cantidades recibidas deben ser enteros de cero en adelante.')
    if (r !== d.cantidad) diferencias++
    await adjust(client, d.id_producto, r, `Compra #${id_compra} (recepción)`)
    if (r > 0) await client.query('UPDATE producto SET precio_compra = $1 WHERE id_producto = $2', [d.precio_unitario, d.id_producto])
    await client.query('UPDATE compra_producto SET cantidad_recibida = $1 WHERE id_compra = $2 AND id_producto = $3', [r, id_compra, d.id_producto])
  }
  const nota = text(novedad).slice(0, 255) || null
  if (diferencias && !nota) throw bad('Las cantidades recibidas difieren de las pedidas: registra la novedad.')
  await client.query(
    "UPDATE compra SET estado = 'Recibida', fecha_recepcion = NOW(), novedad = $1 WHERE id_compra = $2",
    [nota, id_compra],
  )
  await registrarEstado(client, 'compra', id_compra, 'Recibida', nota)
}

// Anular una compra Recibida resta del stock lo que ingresó (falla si esas unidades ya se vendieron).
// Pendiente o En tránsito no habían movido el stock.
export async function anularCompra(client, id_compra, motivo) {
  const { rows } = await client.query('SELECT * FROM compra WHERE id_compra = $1 FOR UPDATE', [id_compra])
  const compra = rows[0]
  if (!compra) throw notFound('La compra no existe.')
  if (compra.estado === 'Anulada') throw bad('La compra ya está anulada.')
  if (compra.estado === 'Recibida') await revertirCompra(client, id_compra, `Anulación compra #${id_compra}`)
  const razon = text(motivo).slice(0, 255) || null
  await client.query("UPDATE compra SET estado = 'Anulada', motivo_anulacion = $1 WHERE id_compra = $2", [razon, id_compra])
  await registrarEstado(client, 'compra', id_compra, 'Anulada', razon)
}

// Inventario ciego: deja las existencias en lo contado y registra el ajuste (faltante o sobrante).
// items: [{ id_producto, contado }]
export async function ajustarInventario(client, items) {
  if (!Array.isArray(items) || !items.length) throw bad('No hay conteos para ajustar.')
  const conteos = new Map()
  for (const i of items) {
    const id = Number(i?.id_producto)
    const contado = Number(i?.contado)
    if (!Number.isInteger(id) || id <= 0) throw bad('Hay un conteo sin producto.')
    if (!Number.isInteger(contado) || contado < 0) throw bad('Las cantidades contadas deben ser enteros de cero en adelante.')
    conteos.set(id, contado)
  }
  const prods = await lockProducts(client, [...conteos.keys()])
  const ajustes = []
  for (const [id, contado] of conteos) {
    const p = prods.get(id)
    if (!p) throw bad('Hay un producto que no existe.')
    const diferencia = contado - p.existencia_actual
    if (!diferencia) continue
    await adjust(client, id, diferencia, 'Inventario ciego', 'Ajuste')
    ajustes.push({ id_producto: id, diferencia })
  }
  return ajustes
}

/* ------------------------------ Devoluciones ------------------------------ */

const devueltas = async (client, id_pedido, id_producto, exceptId = 0) => {
  const { rows } = await client.query(
    `SELECT COALESCE(SUM(cantidad), 0) AS n
     FROM detalle_devolucion
     WHERE id_pedido = $1
       AND id_producto = $2
       AND estado <> 'Rechazada'
       AND id_detalle_devolucion <> $3`,
    [id_pedido, id_producto, exceptId],
  )
  return Number(rows[0].n)
}

export async function crearDevolucion(client, { id_pedido, id_producto, cantidad, motivo }, { soloCliente } = {}) {
  const { rows: pRows } = await client.query('SELECT * FROM pedido WHERE id_pedido = $1', [id_pedido])
  const pedido = pRows[0]
  if (!pedido || (soloCliente && pedido.id_cliente !== soloCliente)) throw bad('Selecciona un pedido.')
  if (pedido.id_estado_pedido !== ESTADO.ENTREGADO) {
    throw bad('Solo se pueden devolver productos de pedidos Entregados.')
  }
  const { rows: lRows } = await client.query(
    'SELECT * FROM detalle_pedido WHERE id_pedido = $1 AND id_producto = $2 FOR UPDATE',
    [id_pedido, id_producto],
  )
  const linea = lRows[0]
  if (!linea) throw bad('Selecciona un producto de ese pedido.')
  if (!Number.isInteger(cantidad) || cantidad <= 0) {
    throw bad('La cantidad debe ser un entero mayor a cero.')
  }
  const disponible = linea.cantidad - (await devueltas(client, id_pedido, id_producto))
  if (cantidad > disponible) {
    throw bad(`Solo se pueden devolver ${disponible} unidad(es) de este producto en el pedido.`)
  }
  if (!text(motivo)) throw bad('Escribe el motivo de la devolución.')
  const monto = Math.round(cantidad * linea.precio_unitario * (1 + config.ivaRate) * 100) / 100
  const { rows } = await client.query(
    `INSERT INTO detalle_devolucion (id_pedido, id_producto, fecha_devolucion, motivo, cantidad, monto_favor, estado)
     VALUES ($1, $2, NOW(), $3, $4, $5, 'Pendiente')
     RETURNING id_detalle_devolucion`,
    [id_pedido, id_producto, text(motivo).slice(0, 255), cantidad, monto],
  )
  return rows[0].id_detalle_devolucion
}

// Al pasar a Finalizada el producto vuelve al stock; si se sale de Finalizada, se descuenta de nuevo.
export async function cambiarEstadoDevolucion(client, id, estado) {
  const { rows } = await client.query(
    'SELECT * FROM detalle_devolucion WHERE id_detalle_devolucion = $1 FOR UPDATE',
    [id],
  )
  const dev = rows[0]
  if (!dev) throw notFound('La devolución no existe.')
  if (dev.estado === estado) return
  const prods = await lockProducts(client, [dev.id_producto])
  const producto = prods.get(dev.id_producto)

  if (dev.estado === 'Rechazada') {
    // al reabrir una devolución rechazada, la cantidad debe volver a caber en lo vendido
    const { rows: lRows } = await client.query(
      'SELECT cantidad FROM detalle_pedido WHERE id_pedido = $1 AND id_producto = $2',
      [dev.id_pedido, dev.id_producto],
    )
    const linea = lRows[0]
    if ((await devueltas(client, dev.id_pedido, dev.id_producto, id)) + dev.cantidad > linea.cantidad) {
      throw bad('No se puede reabrir: otras devoluciones ya cubren las unidades vendidas.')
    }
  }
  if (dev.estado === 'Finalizada') {
    if (producto.existencia_actual < dev.cantidad) {
      throw bad('No se puede cambiar el estado: las unidades reingresadas ya se vendieron.')
    }
    await adjust(client, dev.id_producto, -dev.cantidad, `Devolución #${id} reabierta`)
  }
  if (estado === 'Finalizada') await adjust(client, dev.id_producto, dev.cantidad, `Devolución #${id}`)
  await client.query(
    'UPDATE detalle_devolucion SET estado = $1 WHERE id_detalle_devolucion = $2',
    [estado, id],
  )
}