// Piezas compartidas por los módulos del panel administrativo.
import { createContext, useContext } from 'react'
import { Icon, Brand, Button, money } from '../../components/ui'
import { totales, productoDe, IVA_POR_DEFECTO } from '../../lib/db.js'

// Contexto con la base de datos, la sesión y los permisos del rol
export const ContextoAdmin = createContext(null)
export const useAdmin = () => useContext(ContextoAdmin)

// Módulos del menú: [etiqueta, página, ícono, permiso (tabla permiso)]
export const MENU = [
  ['Dashboard', 'admin-dashboard', 'grid', 'Dashboard'],
  ['Categorías', 'admin-categorias', 'tag', 'Categorías'],
  ['Productos', 'admin-productos', 'box', 'Productos'],
  ['Proveedores', 'admin-proveedores', 'users', 'Proveedores'],
  ['Compras', 'admin-compras', 'cart', 'Compras'],
  ['Pedidos', 'admin-pedidos', 'truck', 'Pedidos'],
  ['Clientes', 'admin-clientes', 'users', 'Clientes'],
  ['Devoluciones', 'admin-devoluciones', 'refresh', 'Devoluciones'],
  ['Usuarios', 'admin-usuarios', 'user', 'Usuarios'],
  ['Configuración', 'admin-config', 'gear', 'Roles y permisos'],
]
// Páginas internas que dependen de un módulo del menú
export const PERMISO_DE_PAGINA = { 'admin-historial': ['Clientes', 'Consultar historial'] }

export function MarcoAdmin({ pagina, go, datos, can, onLogout, children }) {
  const visibles = MENU.filter(([, , , permiso]) => can(permiso, 'Consultar'))
  const activa = pagina === 'admin-historial' ? 'admin-clientes' : pagina
  const abrirMenu = (e) => e.currentTarget.closest('.admin').querySelector('.admin-sidebar').classList.toggle('open')
  return (
    <main className="admin">
      <aside className="admin-sidebar">
        <Brand onClick={() => go('home')} />
        <div className="workspace-label">{datos.rolNombre === 'Administrador' ? 'ESPACIO ADMINISTRATIVO' : `ESPACIO DE ${datos.rolNombre.toUpperCase()}`}</div>
        <nav>
          {visibles.map(([etiqueta, destino, icono]) => (
            <button className={activa === destino ? 'active' : ''} onClick={(e) => { go(destino); e.currentTarget.closest('.admin-sidebar').classList.remove('open') }} key={destino}>
              <Icon name={icono} size={19} /> {etiqueta}
            </button>
          ))}
        </nav>
        <div className="admin-profile">
          <div>{datos.iniciales}</div>
          <span><strong>{datos.nombre}</strong><small>{datos.rolNombre}</small></span>
        </div>
        <button className="admin-logout" onClick={onLogout}><Icon name="logout" size={18} /> Cerrar sesión</button>
      </aside>
      <section className="admin-main">
        <header className="admin-header">
          <button className="admin-menu" onClick={abrirMenu} aria-label="Menú"><Icon name="menu" /></button>
          <div>
            <span>{new Intl.DateTimeFormat('es-CO', { day: 'numeric', month: 'long', year: 'numeric' }).format(new Date())}</span>
            <strong>Centro de control</strong>
          </div>
          <div className="admin-header-actions">
            <span className="role-chip">{datos.rolNombre}</span>
            <Button kind="secondary" onClick={() => go('home')}>Ver tienda</Button>
          </div>
        </header>
        <div className="admin-content">{children}</div>
      </section>
    </main>
  )
}

// Editor del DETALLE de un documento maestro/detalle (Compra_Producto / Detalle_Pedido).
// - modo "compra": el precio unitario se digita (precio al que se compra).
// - modo "pedido": el precio unitario es el precio de venta del producto (solo lectura).
// Cada fila permite agregar, editar y quitar ítems: es el CRUD del detalle.
export function EditorLineas({ s, lineas, setLineas, modo, errores = {} }) {
  const activos = s.producto.filter((p) => p.estado === 'Activo' || lineas.some((l) => Number(l.id_producto) === p.id_producto))
  const t = totales(lineas.filter((l) => l.id_producto && Number(l.cantidad) > 0).map((l) => ({ ...l, cantidad: Number(l.cantidad), precio_unitario: Number(l.precio_unitario) || 0, iva_producto: Number(l.iva_producto) || 0 })))
  const cambiar = (i, campo, valor) => {
    const copia = lineas.map((l) => ({ ...l }))
    copia[i][campo] = valor
    if (campo === 'id_producto') {
      const p = productoDe(s, Number(valor))
      if (p) copia[i].precio_unitario = String(modo === 'compra' ? p.precio_compra : p.precio_venta)
    }
    setLineas(copia)
  }
  const agregar = () => setLineas([...lineas, { id_producto: '', cantidad: '1', precio_unitario: '', iva_producto: String(IVA_POR_DEFECTO) }])
  const quitar = (i) => setLineas(lineas.filter((_, k) => k !== i))
  return (
    <div className="detalle-editor">
      <div className="detalle-editor-head">
        <h3>Detalle de {modo === 'compra' ? 'la compra' : 'el pedido'}</h3>
        <Button kind="secondary" onClick={agregar}><Icon name="plus" size={15} /> Agregar producto</Button>
      </div>
      {errores.lineas && <em className="field-error">{errores.lineas}</em>}
      <div className="md-table">
        <div className="md-row md-head">
          <span>Producto</span><span>Cantidad</span><span>Precio unitario</span><span>IVA %</span><span>Subtotal</span><span />
        </div>
        {lineas.map((l, i) => {
          const p = productoDe(s, Number(l.id_producto))
          const sub = (Number(l.cantidad) || 0) * (Number(l.precio_unitario) || 0)
          return (
            <div className="md-row" key={i}>
              <label>
                <select value={l.id_producto} onChange={(e) => cambiar(i, 'id_producto', e.target.value)} aria-label="Producto">
                  <option value="">Selecciona un producto</option>
                  {activos.map((x) => <option key={x.id_producto} value={x.id_producto}>{x.nombre}{modo === 'pedido' ? ` (stock ${x.existencia_actual})` : ''}</option>)}
                </select>
                {errores[`l${i}`] && <em className="field-error">{errores[`l${i}`]}</em>}
              </label>
              <input type="number" min="1" value={l.cantidad} onChange={(e) => cambiar(i, 'cantidad', e.target.value)} aria-label="Cantidad" />
              <input type="number" min="0" value={l.precio_unitario} readOnly={modo === 'pedido'} onChange={(e) => cambiar(i, 'precio_unitario', e.target.value)} aria-label="Precio unitario" />
              <input type="number" min="0" max="100" value={l.iva_producto} onChange={(e) => cambiar(i, 'iva_producto', e.target.value)} aria-label="IVA" />
              <strong>{money(sub)}</strong>
              <button type="button" className="md-remove" onClick={() => quitar(i)} aria-label="Quitar producto"><Icon name="trash" size={16} /></button>
              {modo === 'pedido' && p && Number(l.cantidad) > p.existencia_actual && <em className="field-error md-warning">Solo hay {p.existencia_actual} en stock.</em>}
            </div>
          )
        })}
        {lineas.length === 0 && <p className="md-empty">Aún no hay productos. Usa «Agregar producto».</p>}
      </div>
      <div className="md-totales">
        <div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div>
        <div><span>IVA</span><strong>{money(t.iva)}</strong></div>
        <div className="md-total"><span>Total</span><strong>{money(t.total)}</strong></div>
      </div>
    </div>
  )
}

// Valida las filas del detalle y devuelve { errores, lineas } listas para guardar
export function validarLineas(s, lineas, modo) {
  const errores = {}
  const vistos = new Set()
  if (!lineas.length) errores.lineas = 'Agrega al menos un producto al detalle.'
  lineas.forEach((l, i) => {
    if (!l.id_producto) errores[`l${i}`] = 'Selecciona un producto.'
    else if (vistos.has(String(l.id_producto))) errores[`l${i}`] = 'Este producto ya está en el detalle.'
    else if (!(Number.isInteger(Number(l.cantidad)) && Number(l.cantidad) > 0)) errores[`l${i}`] = 'La cantidad debe ser un entero mayor que 0.'
    else if (modo === 'compra' && !(Number(l.precio_unitario) > 0)) errores[`l${i}`] = 'El precio unitario debe ser mayor que 0.'
    else if (Number(l.iva_producto) < 0 || Number(l.iva_producto) > 100 || l.iva_producto === '') errores[`l${i}`] = 'El IVA debe estar entre 0 y 100.'
    vistos.add(String(l.id_producto))
  })
  return errores
}
