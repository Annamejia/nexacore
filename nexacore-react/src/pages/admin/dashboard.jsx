// Dashboard único (reemplaza al antiguo módulo "Estadísticas"). Todos los números se calculan
// con los datos del sistema (ver lib/dashboard.js). El botón "Personalizar" permite elegir qué
// bloques mostrar; la elección se guarda en el navegador.
import { useMemo, useState } from 'react'
import { Icon, StatusBadge, money, fecha } from '../../components/ui'
import { calcularDashboard, MESES_LARGO } from '../../lib/dashboard.js'
import { useAdmin } from './comunes.jsx'

const CLAVE = 'nexacore-dashboard-bloques'
const etiquetaEje = (v) => (v >= 1e6 ? `$${(v / 1e6).toFixed(1).replace('.', ',')}M` : `$${Math.round(v / 1000)}k`)
const pct = (n) => `${String(n).replace('.', ',')} %`

function Kpi({ etiqueta, valor, periodo, texto, icono, tono = '', accion }) {
  return (
    <article className={`dashboard-kpi ${tono}`}>
      <div className="dashboard-kpi-icon"><Icon name={icono} size={19} /></div>
      <span>{etiqueta}</span>
      <strong>{valor}</strong>
      <small>{periodo}</small>
      <p>{texto}</p>
      {accion}
    </article>
  )
}
function Cabecera({ etiqueta, titulo, periodo, texto, accion }) {
  return (
    <div className="dashboard-panel-head">
      <div><span>{etiqueta}</span><h2>{titulo}</h2><p><b>{periodo}</b> · {texto}</p></div>
      {accion}
    </div>
  )
}
const Vacio = ({ texto = 'Sin datos para este periodo' }) => <p className="dashboard-empty">{texto}</p>

export function Dashboard({ go }) {
  const { s, can, datos } = useAdmin()
  const d = useMemo(() => calcularDashboard(s), [s])
  const [pestana, setPestana] = useState('Ventas')
  const [abierto, setAbierto] = useState(false)

  // Qué bloques puede ver el rol (según sus permisos) y cuáles eligió mostrar el usuario
  const verProductos = can('Productos', 'Consultar')
  const verPedidos = can('Pedidos', 'Consultar')
  const verCompras = can('Compras', 'Consultar')
  const bloques = [
    ['kpis', 'Indicadores principales', true],
    ['ventasCompras', 'Ventas vs. Compras', verCompras && verPedidos],
    ['alertas', 'Alertas de stock', verProductos],
    ['top', 'Top productos del mes', verProductos && verPedidos],
    ['estados', 'Estado de pedidos', verPedidos],
    ['ultimos', 'Últimos pedidos', verPedidos],
    ['pagos', 'Ventas por método de pago', verPedidos],
    ['rentabilidad', 'Análisis de rentabilidad', verCompras && verPedidos],
    ['reportes', 'Reportes', verPedidos],
  ].filter(([, , permitido]) => permitido)
  const [ocultos, setOcultos] = useState(() => {
    try { return new Set(JSON.parse(window.localStorage.getItem(CLAVE) || '[]')) } catch { return new Set() }
  })
  const visible = (clave) => bloques.some(([k]) => k === clave) && !ocultos.has(clave)
  const alternar = (clave) => {
    const n = new Set(ocultos)
    n.has(clave) ? n.delete(clave) : n.add(clave)
    setOcultos(n)
    try { window.localStorage.setItem(CLAVE, JSON.stringify([...n])) } catch { /* sin almacenamiento */ }
  }

  const hoy = new Date()
  const maxBarra = Math.max(1, ...d.ventasCompras.flatMap((x) => [x.ventas, x.compras]))
  const tonos = ['nequi', 'pse', 'card', 'cash']
  const colores = ['var(--dashboard-blue)', 'var(--dashboard-violet)', 'var(--dashboard-cyan)', 'var(--dashboard-amber)']
  let acumulado = 0
  const donut = d.metodos.length
    ? `conic-gradient(${d.metodos.map((m, i) => { const ini = acumulado; acumulado += m.pct; return `${colores[i % 4]} ${ini}% ${acumulado}%` }).join(', ')})`
    : 'var(--line)'
  const maxMunicipio = Math.max(1, ...d.municipios.map((m) => m.ingresos))
  const maxCategoria = Math.max(1, ...d.unidadesCategoria.map((c) => c.unidades))
  const iconoEstado = { Entregado: 'check', 'En proceso': 'refresh', Pendiente: 'history', Cancelado: 'close' }
  const claseEstado = { Entregado: 'delivered', 'En proceso': 'processing', Pendiente: 'pending', Cancelado: 'cancelled' }
  const pestanas = ['Ventas', ...(verCompras ? ['Compras'] : []), 'Por Categoría']

  return (
    <div className="dashboard-page">
      <div className="admin-heading">
        <div>
          <span>RESUMEN GENERAL</span>
          <h1>Dashboard</h1>
          <p>Resumen del negocio · {MESES_LARGO[hoy.getMonth()]} de {hoy.getFullYear()}</p>
        </div>
        <div className="personalizar">
          <button className="button button-secondary" onClick={() => setAbierto(!abierto)}><Icon name="sliders" size={16} /> Personalizar</button>
          {abierto && (
            <div className="personalizar-menu" role="menu">
              <strong>Mostrar en el Dashboard</strong>
              {bloques.map(([clave, nombre]) => (
                <label key={clave}><input type="checkbox" checked={!ocultos.has(clave)} onChange={() => alternar(clave)} /> {nombre}</label>
              ))}
            </div>
          )}
        </div>
      </div>

      {visible('kpis') && (
        <div className="dashboard-kpi-grid">
          {verPedidos && (
            <Kpi etiqueta="Ventas del mes" valor={money(d.ventasActual)} periodo={`${MESES_LARGO[hoy.getMonth()]} de ${hoy.getFullYear()}`} icono="chart"
              texto={d.variacion === null ? 'Sin ventas en el mismo tramo del mes anterior.' : `${d.variacion >= 0 ? '+' : ''}${String(d.variacion).replace('.', ',')} % vs. mes anterior · Mes anterior (mismo tramo): ${money(d.ventasAnterior)}`} />
          )}
          {verPedidos && <Kpi etiqueta="Pedidos registrados" valor={d.pedidosRegistrados} periodo="Últimos 30 días" texto="Todos los estados." icono="cart" tono="violet" />}
          {verPedidos && (
            <Kpi etiqueta="Pedidos activos" valor={d.pedidosActivos} periodo="Estado actual" texto={`Pendiente ${d.pendientes} + En proceso ${d.enProceso}`} icono="truck" tono="blue"
              accion={can('Pedidos', 'Consultar') && <button onClick={() => go('admin-pedidos')}>Ir a Pedidos <Icon name="arrow" size={13} /></button>} />
          )}
          {verProductos && <Kpi etiqueta="Productos disponibles" valor={d.productosDisponibles} periodo="Estado actual" texto="Productos activos con existencia." icono="box" tono="cyan" />}
          {verProductos && (
            <Kpi etiqueta="Productos con stock bajo" valor={d.stockBajo} periodo="Estado actual" texto="Existencia igual o menor al stock mínimo." icono="info" tono="amber"
              accion={<button onClick={() => go('admin-productos')}>Ir a Productos <Icon name="arrow" size={13} /></button>} />
          )}
        </div>
      )}

      {(visible('ventasCompras') || visible('alertas')) && (
        <div className="dashboard-row dashboard-row-sales">
          {visible('ventasCompras') && (
            <section className="panel dashboard-block dashboard-wide">
              <Cabecera etiqueta="FLUJO COMERCIAL" titulo="Ventas vs. Compras" periodo="Últimos 6 meses" texto="Ventas: pedidos En proceso o Entregado. Compras: no anuladas." />
              <div className="dashboard-legend"><span><i className="sales" /> Ventas</span><span><i className="purchases" /> Compras</span></div>
              <div className="dashboard-grouped-chart">
                <div className="dashboard-axis">
                  {[1, 0.75, 0.5, 0.25, 0].map((f) => <span key={f}>{etiquetaEje(maxBarra * f)}</span>)}
                </div>
                <div className="dashboard-bar-plot">
                  {d.ventasCompras.map((m, i) => (
                    <div className="dashboard-bar-group" key={`${m.mes}${i}`}>
                      <div>
                        <i className="dashboard-chart-bar sales dashboard-tooltip" style={{ height: `${(m.ventas / maxBarra) * 100}%` }} data-tip={`Ventas ${money(m.ventas)}`} />
                        <i className="dashboard-chart-bar purchases dashboard-tooltip" style={{ height: `${(m.compras / maxBarra) * 100}%` }} data-tip={`Compras ${money(m.compras)}`} />
                      </div>
                      <span>{m.mes}</span>
                      {m.actual && <small>mes en curso</small>}
                    </div>
                  ))}
                </div>
              </div>
            </section>
          )}
          {visible('alertas') && (
            <section className="panel dashboard-block">
              <Cabecera etiqueta="PRODUCTOS" titulo="Alertas de stock" periodo="Estado actual" texto="Productos activos en o por debajo del mínimo."
                accion={<button className="dashboard-link" onClick={() => go('admin-productos')}>Ver productos <Icon name="arrow" size={14} /></button>} />
              <div className="dashboard-stock-list">
                {d.alertas.length === 0 && <Vacio texto="Ningún producto está en alerta." />}
                {d.alertas.map((a) => {
                  const tono = a.pct <= 50 ? 'critical' : a.pct < 100 ? 'warning' : 'limit'
                  return (
                    <div className="dashboard-stock-row" key={a.id}>
                      <div><strong>{a.nombre}</strong><span>Existencia {a.existencia} · Mínimo {a.minimo}</span></div>
                      <b className={tono}>{a.pct}%</b>
                      <div className={`dashboard-stock-track dashboard-tooltip ${tono}`} data-tip={`${a.existencia} unidades · ${a.pct}% del mínimo`}>
                        <i style={{ width: `${Math.min(a.pct, 100)}%` }} /><em aria-label={`Stock mínimo: ${a.minimo}`} />
                      </div>
                    </div>
                  )
                })}
              </div>
            </section>
          )}
        </div>
      )}

      {(visible('top') || visible('estados')) && (
        <div className="dashboard-row dashboard-row-orders">
          {visible('top') && (
            <section className="panel dashboard-block">
              <Cabecera etiqueta="VENTAS" titulo="Top productos del mes" periodo="Mes en curso" texto="Por unidades vendidas." />
              <div className="table-wrap dashboard-table">
                <table>
                  <thead><tr><th>#</th><th>Producto</th><th>Unidades</th><th>Ingresos</th><th>Stock</th></tr></thead>
                  <tbody>
                    {d.topProductos.map((p, i) => (
                      <tr key={p.id}><td>{i + 1}</td><td><strong>{p.nombre}</strong></td><td>{p.unidades}</td><td>{money(p.ingresos)}</td><td>{p.stock} {p.bajo && <span className="dashboard-low-badge">Stock bajo</span>}</td></tr>
                    ))}
                    {!d.topProductos.length && <tr><td colSpan={5}><Vacio /></td></tr>}
                  </tbody>
                </table>
              </div>
            </section>
          )}
          {visible('estados') && (
            <section className="panel dashboard-block">
              <Cabecera etiqueta="PEDIDOS" titulo="Estado de pedidos" periodo="Últimos 30 días" texto="Cantidad y valor por estado." />
              <div className="dashboard-status-bar" aria-label="Distribución de estados">
                {d.estadosPedido.filter((e) => e.cantidad > 0).map((e) => <i key={e.nombre} className={`dashboard-tooltip ${claseEstado[e.nombre]}`} style={{ width: `${e.porcentaje}%` }} data-tip={`${e.nombre} · ${e.cantidad} pedidos · ${pct(e.porcentaje)}`} />)}
              </div>
              <div className="dashboard-status-list">
                {[...d.estadosPedido].sort((a, b) => b.cantidad - a.cantidad).map((e) => (
                  <div key={e.nombre}>
                    <span className={claseEstado[e.nombre]}><Icon name={iconoEstado[e.nombre]} size={14} /> {e.nombre}</span>
                    <b>{e.cantidad}</b><small>{pct(e.porcentaje)}</small><strong>{money(e.dinero)}</strong>
                  </div>
                ))}
              </div>
            </section>
          )}
        </div>
      )}

      {(visible('ultimos') || visible('pagos')) && (
        <div className="dashboard-row">
          {visible('ultimos') && (
            <section className="panel dashboard-block">
              <Cabecera etiqueta="PEDIDOS" titulo="Últimos pedidos" periodo="Más recientes" texto="Los cinco últimos registrados."
                accion={<button className="dashboard-link" onClick={() => go('admin-pedidos')}>Ver todos <Icon name="arrow" size={14} /></button>} />
              <div className="table-wrap dashboard-table">
                <table>
                  <thead><tr><th>Pedido</th><th>Cliente</th><th>Fecha</th><th>Total</th><th>Estado</th></tr></thead>
                  <tbody>
                    {d.ultimos.map((p) => <tr key={p.id}><td><strong>{p.codigo}</strong></td><td>{p.cliente}</td><td>{fecha(p.fecha)}</td><td>{money(p.total)}</td><td><StatusBadge label={p.estado} /></td></tr>)}
                  </tbody>
                </table>
              </div>
            </section>
          )}
          {visible('pagos') && (
            <section className="panel dashboard-block">
              <Cabecera etiqueta="PAGOS" titulo="Ventas por método de pago" periodo="Últimos 30 días" texto="Participación de cada método." />
              {d.metodos.length === 0 ? <Vacio /> : (
                <div className="dashboard-payment-layout">
                  <div className="dashboard-donut dashboard-tooltip" style={{ background: donut }} data-tip={`${money(d.totalVentas30)} · 100% de las ventas`}>
                    <div><strong>{money(d.totalVentas30)}</strong><span>{d.ventas30} ventas</span></div>
                  </div>
                  <div className="dashboard-payment-list">
                    {d.metodos.map((m, i) => (
                      <div className={`dashboard-tooltip ${tonos[i % 4]}`} data-tip={`${money(m.total)} · ${pct(m.pct)}`} key={m.metodo}>
                        <span><i style={{ background: colores[i % 4] }} /> {m.metodo}</span><b>{m.ventas}</b><small>{money(m.total)}</small><strong>{pct(m.pct)}</strong>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </section>
          )}
        </div>
      )}

      {visible('rentabilidad') && (
        <section className="panel dashboard-block dashboard-profitability">
          <Cabecera etiqueta="RENTABILIDAD" titulo="Análisis de rentabilidad" periodo="Últimos 30 días" texto="Margen = ingresos − costo (precio de compra del producto)." />
          <div className="table-wrap dashboard-table">
            <table>
              <thead><tr><th>Categoría</th><th>Ingresos</th><th>Margen bruto</th><th>Margen %</th></tr></thead>
              <tbody>
                {d.rentabilidad.map((r) => (
                  <tr key={r.categoria}><td><strong>{r.categoria}</strong></td><td>{money(r.ingresos)}</td><td>{money(r.margen)}</td>
                    <td><div className="margin-meter"><i style={{ width: `${Math.max(0, Math.min(100, r.pct))}%` }} /><span>{pct(r.pct)}</span></div></td></tr>
                ))}
                {!d.rentabilidad.length && <tr><td colSpan={4}><Vacio /></td></tr>}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {visible('reportes') && (
        <section className="panel dashboard-block dashboard-reports">
          <Cabecera etiqueta="REPORTES" titulo="Reportes" periodo="Según la pestaña" texto="Ventas, compras y unidades por categoría." />
          <div className="dashboard-tabs" role="tablist" aria-label="Tipos de reporte">
            {pestanas.map((t) => <button key={t} role="tab" aria-selected={pestana === t} className={pestana === t ? 'active' : ''} onClick={() => setPestana(t)}>{t}</button>)}
          </div>
          {pestana === 'Ventas' && (
            <div className="dashboard-report-content">
              <div className="dashboard-report-copy"><b>Ventas por municipio</b><span>Últimos 90 días</span><p>Ingresos y número de pedidos según el municipio del cliente.</p></div>
              {d.municipios.length === 0 ? <Vacio /> : (
                <div className="dashboard-geo-chart">
                  {d.municipios.map((m) => (
                    <div key={m.municipio}>
                      <div className="dashboard-tooltip" style={{ height: `${(m.ingresos / maxMunicipio) * 100}%` }} data-tip={`${m.pedidos} pedidos · ${money(m.ingresos)}`} />
                      <strong>{m.pedidos}</strong><span>{m.municipio}</span><small>{money(m.ingresos)}</small>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
          {pestana === 'Compras' && verCompras && (
            <div className="dashboard-report-content">
              <div className="dashboard-report-copy"><b>Compras por proveedor</b><span>Últimos 90 días</span><p>Participación de cada proveedor en el gasto de compras.</p>
                <button className="dashboard-link" onClick={() => go('admin-proveedores')}>Ver proveedores <Icon name="arrow" size={14} /></button></div>
              <div className="table-wrap dashboard-table">
                <table>
                  <thead><tr><th>Proveedor</th><th>Órdenes</th><th>Total comprado</th><th>% del gasto</th></tr></thead>
                  <tbody>
                    {d.proveedores.map((p) => <tr key={p.proveedor}><td><strong>{p.proveedor}</strong></td><td>{p.ordenes}</td><td>{money(p.total)}</td><td><div className="margin-meter"><i style={{ width: `${p.pct}%` }} /><span>{pct(p.pct)}</span></div></td></tr>)}
                    {!d.proveedores.length && <tr><td colSpan={4}><Vacio /></td></tr>}
                  </tbody>
                </table>
              </div>
            </div>
          )}
          {pestana === 'Por Categoría' && (
            <div className="dashboard-report-content">
              <div className="dashboard-report-copy"><b>Unidades vendidas por categoría</b><span>Mes en curso</span><p>Incluye las categorías sin ventas.</p></div>
              <div className="dashboard-category-bars">
                {d.unidadesCategoria.map((c) => (
                  <div key={c.categoria}>
                    <span>{c.categoria}</span>
                    <div className="dashboard-tooltip" data-tip={`${c.unidades} unidades`}><i style={{ width: `${(c.unidades / maxCategoria) * 100}%` }} /></div>
                    <strong>{c.unidades} unidades</strong>
                  </div>
                ))}
              </div>
            </div>
          )}
        </section>
      )}

      <aside className="dashboard-calculation-note">
        <Icon name="info" size={19} />
        <div>
          <strong>Cómo se calcula</strong>
          <p>Una venta es un pedido en estado En proceso o Entregado. Los valores son cantidad × precio unitario, sin IVA. Las compras anuladas no se cuentan. Los periodos se actualizan con la fecha actual.</p>
        </div>
      </aside>
      {datos.rolNombre !== 'Administrador' && <p className="muted dashboard-role-note">Estás viendo los bloques que permite tu rol.</p>}
    </div>
  )
}
