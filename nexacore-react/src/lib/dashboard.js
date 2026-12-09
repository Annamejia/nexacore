// =====================================================================
// Indicadores del Dashboard. Cada cálculo reproduce una consulta SQL del
// documento "KPI / Gráficos / Queries", pero ejecutada sobre los datos
// actuales (por eso cambian cuando se registran pedidos, compras, etc.).
//
// Reglas:
//  - Una VENTA es un pedido en estado "En proceso" o "Entregado".
//  - Los valores son cantidad x precio_unitario (sin IVA).
//  - Las compras "Anuladas" no se cuentan.
// =====================================================================
import { lineasPedido, lineasCompra, productoDe, categoriaDe, clienteDe, nombreCompleto, codigoPedido, totalPedido } from './db.js'

// Compras que ya sumaron existencias (las Pendientes o En tránsito del móvil aún no; las Anuladas no cuentan).
const compraConStock = (c) => c.estado === 'Registrada' || c.estado === 'Recibida'

const ESTADOS_VENTA = [2, 3]
const valor = (l) => l.cantidad * l.precio_unitario
const inicioDia = (f) => new Date(f.getFullYear(), f.getMonth(), f.getDate())
const haceDias = (ahora, n) => new Date(inicioDia(ahora).getTime() - n * 86400000)
const suma = (lista) => lista.reduce((a, b) => a + b, 0)

export const MESES = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']
export const MESES_LARGO = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre']

export function calcularDashboard(s, ahora = new Date()) {
  const pedidosVenta = s.pedido.filter((p) => ESTADOS_VENTA.includes(p.id_estado_pedido))
  const ingresosDe = (pedidos) => suma(pedidos.flatMap((p) => lineasPedido(s, p.id_pedido)).map(valor))
  const enRango = (lista, campo, desde, hasta = ahora) => lista.filter((x) => new Date(x[campo]) >= desde && new Date(x[campo]) <= hasta)

  // KPI 1: ventas del mes vs mismo tramo del mes anterior
  const inicioMes = new Date(ahora.getFullYear(), ahora.getMonth(), 1)
  const inicioMesAnt = new Date(ahora.getFullYear(), ahora.getMonth() - 1, 1)
  const mismoTramo = new Date(ahora.getFullYear(), ahora.getMonth() - 1, ahora.getDate(), 23, 59, 59)
  const ventasActual = ingresosDe(enRango(pedidosVenta, 'fecha_pedido', inicioMes))
  const ventasAnterior = ingresosDe(enRango(pedidosVenta, 'fecha_pedido', inicioMesAnt, mismoTramo))
  const variacion = ventasAnterior > 0 ? Math.round(((ventasActual - ventasAnterior) * 1000) / ventasAnterior) / 10 : null

  // Pedidos
  const desde30 = haceDias(ahora, 29)
  const pedidos30 = enRango(s.pedido, 'fecha_pedido', desde30)
  const pedidosActivos = s.pedido.filter((p) => [1, 2].includes(p.id_estado_pedido))
  const estadosPedido = s.estado_pedido.map((e) => {
    const lista = pedidos30.filter((p) => p.id_estado_pedido === e.id_estado_pedido)
    return {
      nombre: e.nombre_estado, cantidad: lista.length,
      porcentaje: pedidos30.length ? Math.round((lista.length * 1000) / pedidos30.length) / 10 : 0,
      dinero: ingresosDe(lista),
    }
  })

  // Inventario (se calcula sobre productos activos)
  const activos = s.producto.filter((p) => p.estado === 'Activo')
  const alertas = activos
    .filter((p) => p.stock_min > 0 && p.existencia_actual <= p.stock_min)
    .map((p) => ({ id: p.id_producto, nombre: p.nombre, existencia: p.existencia_actual, minimo: p.stock_min, pct: Math.round((p.existencia_actual * 100) / p.stock_min) }))
    .sort((a, b) => a.existencia / a.minimo - b.existencia / b.minimo)

  // Ventas vs compras de los últimos 6 meses
  const ventasCompras = []
  for (let m = 5; m >= 0; m--) {
    const d = new Date(ahora.getFullYear(), ahora.getMonth() - m, 1)
    const fin = new Date(d.getFullYear(), d.getMonth() + 1, 1)
    const enMes = (f) => new Date(f) >= d && new Date(f) < fin
    const ventas = ingresosDe(pedidosVenta.filter((p) => enMes(p.fecha_pedido)))
    const compras = suma(s.compra.filter((c) => compraConStock(c) && enMes(c.fecha_compra)).flatMap((c) => lineasCompra(s, c.id_compra)).map(valor))
    ventasCompras.push({ mes: MESES[d.getMonth()], ventas, compras, actual: m === 0 })
  }

  // Top productos del mes
  const porProducto = new Map()
  for (const p of enRango(pedidosVenta, 'fecha_pedido', inicioMes))
    for (const l of lineasPedido(s, p.id_pedido)) {
      const acum = porProducto.get(l.id_producto) || { unidades: 0, ingresos: 0 }
      acum.unidades += l.cantidad
      acum.ingresos += valor(l)
      porProducto.set(l.id_producto, acum)
    }
  const topProductos = [...porProducto.entries()]
    .map(([id, v]) => {
      const p = productoDe(s, id)
      return { id, nombre: p.nombre, ...v, stock: p.existencia_actual, bajo: p.existencia_actual <= p.stock_min }
    })
    .sort((a, b) => b.unidades - a.unidades)
    .slice(0, 5)

  // Últimos pedidos
  const ultimos = [...s.pedido].sort((a, b) => new Date(b.fecha_pedido) - new Date(a.fecha_pedido)).slice(0, 5).map((p) => ({
    id: p.id_pedido, codigo: codigoPedido(p.id_pedido), cliente: nombreCompleto(clienteDe(s, p.id_cliente) || {}),
    fecha: p.fecha_pedido, metodo: p.metodo_pago, total: totalPedido(s, p.id_pedido).total, estado: s.estado_pedido.find((e) => e.id_estado_pedido === p.id_estado_pedido)?.nombre,
  }))

  // Métodos de pago (30 días, solo ventas)
  const ventas30 = enRango(pedidosVenta, 'fecha_pedido', desde30)
  const totalVentas30 = ingresosDe(ventas30)
  const metodos = [...new Set(ventas30.map((p) => p.metodo_pago))].map((metodo) => {
    const lista = ventas30.filter((p) => p.metodo_pago === metodo)
    const total = ingresosDe(lista)
    return { metodo, ventas: lista.length, total, pct: totalVentas30 ? Math.round((total * 1000) / totalVentas30) / 10 : 0 }
  }).sort((a, b) => b.total - a.total)

  // Rentabilidad por categoría (30 días): margen = ingresos - costo (precio_compra del producto)
  const rentabilidad = s.categoria.map((c) => {
    let ingresos = 0
    let costo = 0
    for (const p of ventas30)
      for (const l of lineasPedido(s, p.id_pedido)) {
        const prod = productoDe(s, l.id_producto)
        if (prod?.id_categoria !== c.id_categoria) continue
        ingresos += valor(l)
        costo += l.cantidad * prod.precio_compra
      }
    return { categoria: c.nombre, ingresos, margen: ingresos - costo, pct: ingresos ? Math.round(((ingresos - costo) * 1000) / ingresos) / 10 : 0 }
  }).filter((r) => r.ingresos > 0).sort((a, b) => b.margen - a.margen)

  // Ventas por municipio (90 días)
  const ventas90 = enRango(pedidosVenta, 'fecha_pedido', haceDias(ahora, 89))
  const municipios = [...new Set(ventas90.map((p) => clienteDe(s, p.id_cliente)?.municipio).filter(Boolean))].map((municipio) => {
    const lista = ventas90.filter((p) => clienteDe(s, p.id_cliente)?.municipio === municipio)
    return { municipio, pedidos: lista.length, ingresos: ingresosDe(lista) }
  }).sort((a, b) => b.ingresos - a.ingresos)

  // Compras por proveedor (90 días)
  const compras90 = enRango(s.compra.filter(compraConStock), 'fecha_compra', haceDias(ahora, 89))
  const totalCompras90 = suma(compras90.flatMap((c) => lineasCompra(s, c.id_compra)).map(valor))
  const proveedores = s.proveedor.map((pv) => {
    const lista = compras90.filter((c) => c.id_proveedor === pv.id_proveedor)
    const total = suma(lista.flatMap((c) => lineasCompra(s, c.id_compra)).map(valor))
    return { proveedor: pv.razon_social, ordenes: lista.length, total, pct: totalCompras90 ? Math.round((total * 1000) / totalCompras90) / 10 : 0 }
  }).filter((p) => p.ordenes > 0).sort((a, b) => b.total - a.total)

  // Unidades por categoría (mes en curso), incluye categorías sin ventas
  const unidadesCategoria = s.categoria.map((c) => ({
    categoria: c.nombre,
    unidades: suma(enRango(pedidosVenta, 'fecha_pedido', inicioMes).flatMap((p) => lineasPedido(s, p.id_pedido)).filter((l) => categoriaDe(s, productoDe(s, l.id_producto)?.id_categoria)?.id_categoria === c.id_categoria).map((l) => l.cantidad)),
  })).sort((a, b) => b.unidades - a.unidades)

  return {
    ventasActual, ventasAnterior, variacion, pedidosRegistrados: pedidos30.length, pedidosActivos: pedidosActivos.length,
    pendientes: pedidosActivos.filter((p) => p.id_estado_pedido === 1).length,
    enProceso: pedidosActivos.filter((p) => p.id_estado_pedido === 2).length,
    productosDisponibles: activos.filter((p) => p.existencia_actual > 0).length, stockBajo: alertas.length, alertas,
    estadosPedido, ventasCompras, topProductos, ultimos, metodos, totalVentas30, ventas30: ventas30.length,
    rentabilidad, municipios, proveedores, unidadesCategoria,
  }
}
