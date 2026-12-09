// Devoluciones — tabla detalle_devolucion (llave compuesta hacia detalle_pedido).
// Flujo de estados: Pendiente -> En proceso (validar) -> Finalizada (reingresa o ajusta el stock) | Rechazada.
// No existe "garantía" en la base de datos, por eso no se muestra.
import { useState } from 'react'
import { Modal, Button, Seleccion, Entrada, AreaTexto, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, ProgressLine, Icon, money, fecha, useAviso } from '../../components/ui'
import { registrarDevolucion, cambiarEstadoDevolucion, TRANSICIONES_DEVOLUCION, ESTADOS_DEVOLUCION, devueltoDe, lineasPedido, codigoPedido, productoDe, clienteDe, nombreCompleto, buscarPorId } from '../../lib/db.js'
import { requerido, enteroPositivo, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

export function Devoluciones() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [estado, setEstado] = useState('')
  const [modal, setModal] = useState(null)
  const pedidoDe = (d) => buscarPorId(s.pedido, 'id_pedido', d.id_pedido)
  const filas = s.detalle_devolucion
    .filter((d) => (`${codigoPedido(d.id_pedido)} ${productoDe(s, d.id_producto)?.nombre} ${nombreCompleto(clienteDe(s, pedidoDe(d)?.id_cliente) || {})}`).toLowerCase().includes(busqueda.toLowerCase()) && (!estado || d.estado === estado))
    .sort((a, b) => new Date(b.fecha_devolucion) - new Date(a.fecha_devolucion))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="POSVENTA" titulo="Devoluciones" descripcion="Solicitudes de devolución de productos de pedidos entregados." accion={can('Devoluciones', 'Registrar') ? 'Registrar devolución' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por pedido, producto o cliente...">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option>{ESTADOS_DEVOLUCION.map((x) => <option key={x}>{x}</option>)}</select>
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>N° pedido</th><th>Cliente</th><th>Producto</th><th>Fecha</th><th>Motivo</th><th>Cant.</th><th>Monto a favor</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((d) => (
                <tr key={d.id_detalle_devolucion}>
                  <td><strong>{codigoPedido(d.id_pedido)}</strong></td><td>{nombreCompleto(clienteDe(s, pedidoDe(d)?.id_cliente) || {})}</td><td>{productoDe(s, d.id_producto)?.nombre}</td><td>{fecha(d.fecha_devolucion)}</td><td>{d.motivo}</td><td>{d.cantidad}</td><td>{money(d.monto_favor)}</td><td><StatusBadge label={d.estado} /></td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', id: d.id_detalle_devolucion })} />
                    {can('Devoluciones', 'Gestionar') && TRANSICIONES_DEVOLUCION[d.estado].length > 0 && <BotonAccion titulo="Gestionar devolución" icono="refresh" onClick={() => setModal({ tipo: 'gestionar', id: d.id_detalle_devolucion })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={9}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {modal?.tipo === 'form' && <FormularioDevolucion s={s} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && <DetalleDevolucion s={s} id={modal.id} onClose={() => setModal(null)} />}
      {modal?.tipo === 'gestionar' && <Gestionar s={s} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
    </>
  )
}

function DetalleDevolucion({ s, id, onClose }) {
  const d = buscarPorId(s.detalle_devolucion, 'id_detalle_devolucion', id)
  const pedido = buscarPorId(s.pedido, 'id_pedido', d.id_pedido)
  return (
    <Modal title={`Devolución · ${codigoPedido(d.id_pedido)}`} detalle icono="refresh" descripcion="Información general de la solicitud de devolución." ancho="ancho" onClose={onClose} acciones={<Button kind="ghost" onClick={onClose}>Cerrar</Button>}>
      <Detalle filas={[['Cliente', nombreCompleto(clienteDe(s, pedido.id_cliente))], ['Producto', productoDe(s, d.id_producto)?.nombre], ['Fecha de devolución', fecha(d.fecha_devolucion)], ['Cantidad', d.cantidad], ['Motivo', d.motivo], ['Monto a favor', money(d.monto_favor)], ['Estado', d.estado]]} />
      {d.estado === 'Rechazada' ? <div className="status-alert status-alert-danger"><Icon name="close" /><span><strong>Solicitud rechazada</strong>No cumple las condiciones de devolución.</span></div> : <ProgressLine actual={d.estado} tipo="devolucion" />}
    </Modal>
  )
}

function Gestionar({ s, id, onClose, avisar }) {
  const d = buscarPorId(s.detalle_devolucion, 'id_detalle_devolucion', id)
  const opciones = TRANSICIONES_DEVOLUCION[d.estado]
  const [nuevo, setNuevo] = useState(opciones[0])
  const guardar = async () => {
    const r = await cambiarEstadoDevolucion(id, nuevo)
    if (!r.ok) return avisar(r.mensaje, 'error')
    avisar(nuevo === 'Finalizada' ? 'Devolución finalizada y stock reingresado' : `Devolución: ${nuevo}`)
    onClose()
  }
  const p = productoDe(s, d.id_producto)
  return (
    <Modal title="Gestionar devolución" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button kind={nuevo === 'Rechazada' ? 'danger' : 'primary'} onClick={guardar}>{nuevo === 'Rechazada' ? 'Rechazar' : 'Confirmar'}</Button></>}>
      <p>{p.nombre} · {d.cantidad} unidad(es) · <strong>{d.estado}</strong></p>
      <div className="form-grid">
        <Seleccion label={d.estado === 'Pendiente' ? 'Resultado de la validación' : 'Resolución'} required value={nuevo} onChange={(e) => setNuevo(e.target.value)} placeholder="Selecciona" opciones={opciones.map((o) => ({ valor: o, texto: o === 'En proceso' ? 'Aprobar y poner En proceso' : o }))} />
      </div>
      {nuevo === 'Finalizada' && (
        <div className="prototype-note">Al finalizar, las {d.cantidad} unidad(es) regresan al stock de «{p.nombre}».</div>
      )}
    </Modal>
  )
}

function FormularioDevolucion({ s, onClose, avisar }) {
  const [f, setF] = useState({ id_pedido: '', id_producto: '', cantidad: '1', motivo: '' })
  const [errores, setErrores] = useState({})
  const entregados = s.pedido.filter((p) => p.id_estado_pedido === 3).sort((a, b) => b.id_pedido - a.id_pedido)
  const lineas = f.id_pedido ? lineasPedido(s, Number(f.id_pedido)) : []
  const cambiar = (c, v) => { setF({ ...f, [c]: v, ...(c === 'id_pedido' ? { id_producto: '' } : {}) }); setErrores({ ...errores, [c]: '' }) }
  const guardar = async () => {
    const errs = soloErrores({ id_pedido: requerido(f.id_pedido, 'El pedido'), id_producto: requerido(f.id_producto, 'El producto'), cantidad: enteroPositivo(f.cantidad, 'La cantidad'), motivo: requerido(f.motivo, 'El motivo') })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await registrarDevolucion(f)
    if (!r.ok) return setErrores({ cantidad: r.mensaje })
    avisar('Devolución registrada con estado Pendiente')
    onClose()
  }
  return (
    <Modal title="Registrar devolución" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Seleccion wide label="Pedido (solo Entregados)" required value={f.id_pedido} onChange={(e) => cambiar('id_pedido', e.target.value)} opciones={entregados.map((p) => ({ valor: p.id_pedido, texto: `${codigoPedido(p.id_pedido)} · ${nombreCompleto(clienteDe(s, p.id_cliente))} · ${fecha(p.fecha_pedido)}` }))} error={errores.id_pedido} />
        <Seleccion wide label="Producto del pedido" required value={f.id_producto} onChange={(e) => cambiar('id_producto', e.target.value)} placeholder={f.id_pedido ? 'Selecciona un producto' : 'Primero elige el pedido'} opciones={lineas.map((l) => ({ valor: l.id_producto, texto: `${productoDe(s, l.id_producto).nombre} (comprados ${l.cantidad}, disponibles para devolver ${l.cantidad - devueltoDe(s, l.id_pedido, l.id_producto)})` }))} error={errores.id_producto} />
        <Entrada label="Cantidad" required type="number" min="1" value={f.cantidad} onChange={(e) => cambiar('cantidad', e.target.value)} error={errores.cantidad} />
        <AreaTexto wide label="Motivo" required value={f.motivo} onChange={(e) => cambiar('motivo', e.target.value)} error={errores.motivo} />
      </div>
    </Modal>
  )
}
