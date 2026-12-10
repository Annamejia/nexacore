// Compras — formulario MAESTRO/DETALLE: Compra (encabezado) + Compra_Producto (detalle).
// Maestro: proveedor, fecha, estado. Detalle: productos comprados (agregar / editar / quitar ítems).
// Estados (los mismos del aplicativo móvil): Pendiente → En tránsito → Recibida, o Anulada.
// El stock entra cuando la compra queda Recibida (al registrarla ya recibida o al recepcionarla);
// anular una compra Recibida lo resta de nuevo.
import { useState } from 'react'
import { Modal, Confirmar, Button, Seleccion, Entrada, AreaTexto, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, money, fecha, hoyParaInput, useAviso } from '../../components/ui'
import { guardarCompra, anularCompra, marcarCompraEnTransito, recepcionarCompra, lineasCompra, totalCompra, codigoCompra, productoDe, buscarPorId, IVA_POR_DEFECTO, ESTADOS_COMPRA } from '../../lib/db.js'
import { requerido, soloErrores } from '../../lib/validators.js'
import { useAdmin, EditorLineas, validarLineas } from './comunes.jsx'

const porRecibir = (c) => c.estado === 'Pendiente' || c.estado === 'En tránsito'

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
  const enTransito = async (id) => {
    const r = await marcarCompraEnTransito(id)
    r.ok ? avisar(`Compra ${codigoCompra(id)} en tránsito`) : avisar(r.mensaje, 'error')
  }
  return (
    <>
      <EncabezadoAdmin etiqueta="ABASTECIMIENTO" titulo="Compras" descripcion="Registra la mercancía comprada a los proveedores. Las existencias suben cuando la compra queda Recibida." accion={can('Compras', 'Registrar') ? 'Registrar compra' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por número de compra o proveedor...">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option>{ESTADOS_COMPRA.map((e) => <option key={e}>{e}</option>)}</select>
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
                      {can('Compras', 'Editar') && ['Pendiente', 'Recibida'].includes(c.estado) && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', id: c.id_compra })} />}
                      {can('Compras', 'Editar') && c.estado === 'Pendiente' && <BotonAccion titulo="Marcar en tránsito" icono="truck" onClick={() => enTransito(c.id_compra)} />}
                      {can('Compras', 'Editar') && porRecibir(c) && <BotonAccion titulo="Recibir mercancía" icono="check" onClick={() => setModal({ tipo: 'recibir', id: c.id_compra })} />}
                      {can('Compras', 'Anular') && c.estado !== 'Anulada' && <BotonAccion titulo="Anular compra" icono="close" peligro onClick={() => setModal({ tipo: 'anular', id: c.id_compra })} />}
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
      {modal?.tipo === 'recibir' && <RecibirCompra s={s} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'anular' && <AnularCompra s={s} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
    </>
  )
}

function AnularCompra({ s, id, onClose, avisar }) {
  const c = buscarPorId(s.compra, 'id_compra', id)
  const [motivo, setMotivo] = useState('')
  const mensaje = c.estado === 'Recibida'
    ? `Se anulará la compra ${codigoCompra(id)} y se restarán de la existencia los productos que ingresó.`
    : `Se anulará la compra ${codigoCompra(id)}. Aún no había ingresado mercancía, así que la existencia no cambia.`
  return (
    <Confirmar title="Anular compra" peligro etiqueta="Anular compra" mensaje={mensaje} onClose={onClose}
      onConfirm={async () => { const r = await anularCompra(id, motivo); r.ok ? avisar('Compra anulada') : avisar(r.mensaje, 'error'); onClose() }}>
      <AreaTexto label="Motivo de la anulación" value={motivo} onChange={(e) => setMotivo(e.target.value)} />
    </Confirmar>
  )
}

// Recepción de mercancía: se cuenta lo que llegó; si difiere de lo pedido, la novedad es obligatoria.
function RecibirCompra({ s, id, onClose, avisar }) {
  const lineas = lineasCompra(s, id)
  const [recibidas, setRecibidas] = useState(Object.fromEntries(lineas.map((l) => [l.id_producto, String(l.cantidad)])))
  const [novedad, setNovedad] = useState('')
  const [error, setError] = useState('')
  const diferencias = lineas.filter((l) => Number(recibidas[l.id_producto]) !== l.cantidad).length
  const guardar = async () => {
    if (lineas.some((l) => !/^\d+$/.test(recibidas[l.id_producto] ?? ''))) return setError('Las cantidades recibidas deben ser enteros de cero en adelante.')
    if (diferencias && !novedad.trim()) return setError('Lo recibido difiere de lo pedido: escribe la novedad.')
    const r = await recepcionarCompra(id, lineas.map((l) => ({ id_producto: l.id_producto, cantidad_recibida: Number(recibidas[l.id_producto]) })), novedad.trim())
    if (!r.ok) return setError(r.mensaje)
    avisar(`Compra ${codigoCompra(id)} recibida y existencias actualizadas`)
    onClose()
  }
  return (
    <Modal title={`Recibir mercancía · ${codigoCompra(id)}`} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Confirmar recepción</Button></>}>
      <p>Indica cuántas unidades llegaron de cada producto. Esas unidades se suman a la existencia y la compra queda <strong>Recibida</strong>.</p>
      <div className="md-table">
        <div className="md-row md-head"><span>Producto</span><span>Pedidas</span><span>Recibidas</span></div>
        {lineas.map((l) => (
          <div className="md-row" key={l.id_producto}>
            <span>{productoDe(s, l.id_producto)?.nombre}</span><span>{l.cantidad}</span>
            <input type="number" min="0" aria-label={`Recibidas de ${productoDe(s, l.id_producto)?.nombre}`} value={recibidas[l.id_producto]}
              onChange={(e) => { setRecibidas({ ...recibidas, [l.id_producto]: e.target.value }); setError('') }} />
          </div>
        ))}
      </div>
      <div className="form-grid">
        <AreaTexto wide label="Novedad" required={diferencias > 0} value={novedad} onChange={(e) => { setNovedad(e.target.value); setError('') }} error={error} />
      </div>
    </Modal>
  )
}

function DetalleCompra({ s, id, onClose }) {
  const c = buscarPorId(s.compra, 'id_compra', id)
  const prov = buscarPorId(s.proveedor, 'id_proveedor', c.id_proveedor)
  const t = totalCompra(s, id)
  const filas = [['Proveedor', prov?.razon_social], ['Documento', `${prov?.tipo_documento} ${prov?.numero_documento}`], ['Fecha de compra', fecha(c.fecha_compra)], ['Estado', c.estado]]
  if (c.fecha_recepcion) filas.push(['Fecha de recepción', fecha(c.fecha_recepcion)])
  if (c.novedad) filas.push(['Novedad', c.novedad])
  if (c.motivo_anulacion) filas.push(['Motivo de anulación', c.motivo_anulacion])
  return (
    <Modal title={`Compra ${codigoCompra(id)}`} detalle icono="cart" descripcion="Resumen de la compra y sus productos registrados." ancho="ancho" onClose={onClose} acciones={<Button kind="ghost" onClick={onClose}>Cerrar</Button>}>
      <Detalle filas={filas} />
      <div className="md-table solo-lectura">
        <div className="md-row md-head"><span>Producto</span><span>Cantidad</span><span>Recibidas</span><span>Precio unitario</span><span>IVA %</span><span>Subtotal</span></div>
        {lineasCompra(s, id).map((l) => (
          <div className="md-row" key={l.id_producto}><span>{productoDe(s, l.id_producto)?.nombre}</span><span>{l.cantidad}</span><span>{l.cantidad_recibida ?? '—'}</span><span>{money(l.precio_unitario)}</span><span>{l.iva_producto}</span><strong>{money(l.cantidad * l.precio_unitario)}</strong></div>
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
  const [estadoInicial, setEstadoInicial] = useState('Recibida')
  const [lineas, setLineas] = useState(
    original ? lineasCompra(s, id).map((l) => ({ id_producto: String(l.id_producto), cantidad: String(l.cantidad), precio_unitario: String(l.precio_unitario), iva_producto: String(l.iva_producto) }))
      : [{ id_producto: '', cantidad: '1', precio_unitario: '', iva_producto: String(IVA_POR_DEFECTO) }],
  )
  const [errores, setErrores] = useState({})
  const guardar = async () => {
    const errs = { ...soloErrores({ proveedor: requerido(proveedor, 'El proveedor'), fecha: requerido(fechaCompra, 'La fecha') }), ...validarLineas(s, lineas, 'compra') }
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarCompra({ id_compra: id, id_proveedor: proveedor, fecha_compra: fechaCompra, pendiente: !id && estadoInicial === 'Pendiente', lineas })
    if (!r.ok) return setErrores({ lineas: r.mensaje })
    avisar(id ? 'Compra actualizada' : estadoInicial === 'Pendiente' ? 'Compra registrada como Pendiente: las existencias suben al recibirla' : 'Compra registrada y existencias actualizadas')
    onClose()
  }
  return (
    <Modal title={id ? `Editar compra ${codigoCompra(id)}` : 'Registrar compra'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar compra</Button></>}>
      <div className="form-grid">
        <Seleccion label="Proveedor" required value={proveedor} onChange={(e) => { setProveedor(e.target.value); setErrores({ ...errores, proveedor: '' }) }} opciones={s.proveedor.filter((p) => p.estado === 'Activo' || String(p.id_proveedor) === proveedor).map((p) => ({ valor: p.id_proveedor, texto: p.razon_social }))} error={errores.proveedor} />
        <Entrada label="Fecha de compra" required type="datetime-local" value={fechaCompra} onChange={(e) => setFechaCompra(e.target.value)} error={errores.fecha} />
        {original
          ? <Entrada label="Estado" value={original.estado} disabled readOnly />
          : <Seleccion label="Estado inicial" required value={estadoInicial} onChange={(e) => setEstadoInicial(e.target.value || 'Recibida')} opciones={[{ valor: 'Recibida', texto: 'Recibida (la mercancía ya llegó)' }, { valor: 'Pendiente', texto: 'Pendiente (orden al proveedor)' }]} />}
      </div>
      {!original && estadoInicial === 'Pendiente' && <div className="prototype-note">La compra queda Pendiente: las existencias suben cuando se registre la recepción de la mercancía.</div>}
      {original?.estado === 'Recibida' && <div className="prototype-note">Al guardar se ajusta la existencia con las nuevas cantidades.</div>}
      <EditorLineas s={s} lineas={lineas} setLineas={(v) => { setLineas(v); setErrores((e) => Object.fromEntries(Object.entries(e).filter(([k]) => !/^l/.test(k)))) }} modo="compra" errores={errores} />
    </Modal>
  )
}
