// Compras — formulario MAESTRO/DETALLE: Compra (encabezado) + Compra_Producto (detalle).
// Maestro: proveedor, fecha, estado. Detalle: productos comprados (agregar / editar / quitar ítems).
// Al guardar se SUMA la cantidad a la existencia de cada producto; al anular se revierte.
import { useState } from 'react'
import { Modal, Confirmar, Button, Seleccion, Entrada, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, money, fecha, hoyParaInput, useAviso } from '../../components/ui'
import { guardarCompra, anularCompra, lineasCompra, totalCompra, codigoCompra, productoDe, buscarPorId, IVA_POR_DEFECTO } from '../../lib/db.js'
import { requerido, soloErrores } from '../../lib/validators.js'
import { useAdmin, EditorLineas, validarLineas } from './comunes.jsx'

export function Compras() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [estado, setEstado] = useState('')
  const [desde, setDesde] = useState('')
  const [hasta, setHasta] = useState('')
  const [modal, setModal] = useState(null)
  const proveedorDe = (c) => buscarPorId(s.proveedor, 'id_proveedor', c.id_proveedor)?.razon_social || ''
  const filas = s.compra
    .filter((c) => (`${codigoCompra(c.id_compra)} ${proveedorDe(c)}`).toLowerCase().includes(busqueda.toLowerCase()) && (!estado || c.estado === estado) &&
      (!desde || new Date(c.fecha_compra) >= new Date(`${desde}T00:00`)) && (!hasta || new Date(c.fecha_compra) <= new Date(`${hasta}T23:59`)))
    .sort((a, b) => new Date(b.fecha_compra) - new Date(a.fecha_compra))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="ABASTECIMIENTO" titulo="Compras" descripcion="Registra la mercancía comprada a los proveedores. Cada compra suma existencias." accion={can('Compras', 'Registrar') ? 'Registrar compra' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por número de compra o proveedor...">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option><option>Registrada</option><option>Pendiente</option><option>En tránsito</option><option>Recibida</option><option>Anulada</option></select>
          <input type="date" value={desde} onChange={(e) => setDesde(e.target.value)} aria-label="Desde" />
          <input type="date" value={hasta} onChange={(e) => setHasta(e.target.value)} aria-label="Hasta" />
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>N° compra</th><th>Proveedor</th><th>Fecha</th><th>Ítems</th><th>Subtotal</th><th>IVA</th><th>Total</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((c) => {
                const t = totalCompra(s, c.id_compra)
                return (
                  <tr key={c.id_compra}>
                    <td><strong>{codigoCompra(c.id_compra)}</strong></td><td>{proveedorDe(c)}</td><td>{fecha(c.fecha_compra)}</td><td>{lineasCompra(s, c.id_compra).length}</td>
                    <td>{money(t.subtotal)}</td><td>{money(t.iva)}</td><td><strong>{money(t.total)}</strong></td><td><StatusBadge label={c.estado} /></td>
                    <td className="table-actions">
                      <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', id: c.id_compra })} />
                      {can('Compras', 'Editar') && c.estado === 'Registrada' && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', id: c.id_compra })} />}
                      {can('Compras', 'Anular') && ['Registrada', 'Pendiente', 'En tránsito'].includes(c.estado) && <BotonAccion titulo="Anular compra" icono="close" peligro onClick={() => setModal({ tipo: 'anular', id: c.id_compra })} />}
                    </td>
                  </tr>
                )
              })}
              {!filas.length && <tr><td colSpan={9}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {modal?.tipo === 'form' && <FormularioCompra s={s} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && <DetalleCompra s={s} id={modal.id} onClose={() => setModal(null)} />}
      {modal?.tipo === 'anular' && (
        <Confirmar title="Anular compra" peligro etiqueta="Anular compra" mensaje={`Se anulará la compra ${codigoCompra(modal.id)} y se restarán de la existencia los productos que ingresó.`} onClose={() => setModal(null)}
          onConfirm={async () => { const r = await anularCompra(modal.id); r.ok ? avisar('Compra anulada') : avisar(r.mensaje, 'error'); setModal(null) }} />
      )}
    </>
  )
}

function DetalleCompra({ s, id, onClose }) {
  const c = buscarPorId(s.compra, 'id_compra', id)
  const prov = buscarPorId(s.proveedor, 'id_proveedor', c.id_proveedor)
  const t = totalCompra(s, id)
  return (
    <Modal title={`Compra ${codigoCompra(id)}`} detalle icono="cart" descripcion="Resumen de la compra y sus productos registrados." ancho="ancho" onClose={onClose} acciones={<Button kind="ghost" onClick={onClose}>Cerrar</Button>}>
      <Detalle filas={[['Proveedor', prov?.razon_social], ['Documento', `${prov?.tipo_documento} ${prov?.numero_documento}`], ['Fecha de compra', fecha(c.fecha_compra)], ['Estado', c.estado]]} />
      <div className="md-table solo-lectura">
        <div className="md-row md-head"><span>Producto</span><span>Cantidad</span><span>Precio unitario</span><span>IVA %</span><span>Subtotal</span></div>
        {lineasCompra(s, id).map((l) => (
          <div className="md-row" key={l.id_producto}><span>{productoDe(s, l.id_producto)?.nombre}</span><span>{l.cantidad}</span><span>{money(l.precio_unitario)}</span><span>{l.iva_producto}</span><strong>{money(l.cantidad * l.precio_unitario)}</strong></div>
        ))}
      </div>
      <div className="md-totales"><div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div><div><span>IVA</span><strong>{money(t.iva)}</strong></div><div className="md-total"><span>Total</span><strong>{money(t.total)}</strong></div></div>
    </Modal>
  )
}

function FormularioCompra({ s, id, onClose, avisar }) {
  const original = id ? buscarPorId(s.compra, 'id_compra', id) : null
  const [proveedor, setProveedor] = useState(original ? String(original.id_proveedor) : '')
  const [fechaCompra, setFechaCompra] = useState(original ? original.fecha_compra.slice(0, 16) : hoyParaInput())
  const [lineas, setLineas] = useState(
    original ? lineasCompra(s, id).map((l) => ({ id_producto: String(l.id_producto), cantidad: String(l.cantidad), precio_unitario: String(l.precio_unitario), iva_producto: String(l.iva_producto) }))
      : [{ id_producto: '', cantidad: '1', precio_unitario: '', iva_producto: String(IVA_POR_DEFECTO) }],
  )
  const [errores, setErrores] = useState({})
  const guardar = async () => {
    const errs = { ...soloErrores({ proveedor: requerido(proveedor, 'El proveedor'), fecha: requerido(fechaCompra, 'La fecha') }), ...validarLineas(s, lineas, 'compra') }
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarCompra({ id_compra: id, id_proveedor: proveedor, fecha_compra: fechaCompra, lineas })
    if (!r.ok) return setErrores({ lineas: r.mensaje })
    avisar(id ? 'Compra actualizada' : 'Compra registrada y existencias actualizadas')
    onClose()
  }
  return (
    <Modal title={id ? `Editar compra ${codigoCompra(id)}` : 'Registrar compra'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar compra</Button></>}>
      <div className="form-grid">
        <Seleccion label="Proveedor" required value={proveedor} onChange={(e) => { setProveedor(e.target.value); setErrores({ ...errores, proveedor: '' }) }} opciones={s.proveedor.filter((p) => p.estado === 'Activo' || String(p.id_proveedor) === proveedor).map((p) => ({ valor: p.id_proveedor, texto: p.razon_social }))} error={errores.proveedor} />
        <Entrada label="Fecha de compra" required type="datetime-local" value={fechaCompra} onChange={(e) => setFechaCompra(e.target.value)} error={errores.fecha} />
        <Entrada label="Estado" value={original?.estado || 'Registrada'} disabled readOnly />
      </div>
      <EditorLineas s={s} lineas={lineas} setLineas={(v) => { setLineas(v); setErrores((e) => Object.fromEntries(Object.entries(e).filter(([k]) => !/^l/.test(k)))) }} modo="compra" errores={errores} />
    </Modal>
  )
}
