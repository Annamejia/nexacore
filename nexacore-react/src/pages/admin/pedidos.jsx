// Pedidos — formulario MAESTRO/DETALLE: Pedido (encabezado) + Detalle_Pedido (productos).
// El pedido cubre la compra en línea Y la venta en mostrador: una "venta" es un pedido en estado
// En proceso o Entregado. Por eso NO existe un módulo de Ventas separado.
// Al registrar se RESTA la existencia; al cancelar se devuelve. Los pedidos de la tienda virtual
// restan la existencia cuando se aprueban (Aprobada o En proceso), no al llegar.
import { useEffect, useState } from 'react'
import { Modal, Button, Seleccion, Entrada, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, ProgressLine, Icon, money, fecha, useAviso } from '../../components/ui'
import { guardarPedido, cambiarEstadoPedido, asignarResponsablePedido, transicionesPedido, lineasPedido, totalPedido, codigoPedido, estadoPedidoDe, productoDe, clienteDe, nombreCompleto, buscarPorId, METODOS_PAGO, ORDEN_ESTADOS, IVA_POR_DEFECTO } from '../../lib/db.js'
import { apiBlobRequest } from '../../lib/api.js'
import { requerido, soloErrores } from '../../lib/validators.js'
import { useAdmin, EditorLineas, validarLineas } from './comunes.jsx'

export function Pedidos() {
  const { s, can, datos } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [estado, setEstado] = useState('')
  const [desde, setDesde] = useState('')
  const [hasta, setHasta] = useState('')
  const [modal, setModal] = useState(null)
  const clienteNombre = (p) => nombreCompleto(clienteDe(s, p.id_cliente) || {})
  const filas = s.pedido
    .filter((p) => (`${codigoPedido(p.id_pedido)} ${clienteNombre(p)}`).toLowerCase().includes(busqueda.toLowerCase()) && (!estado || p.id_estado_pedido === Number(estado)) &&
      (!desde || new Date(p.fecha_pedido) >= new Date(`${desde}T00:00`)) && (!hasta || new Date(p.fecha_pedido) <= new Date(`${hasta}T23:59`)))
    .sort((a, b) => new Date(b.fecha_pedido) - new Date(a.fecha_pedido))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="OPERACIÓN" titulo="Pedidos" descripcion="Pedidos de la tienda en línea y ventas en mostrador. Una venta es un pedido En proceso o Entregado." accion={can('Pedidos', 'Registrar') ? 'Registrar pedido' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por número de pedido o cliente...">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option>{[...ORDEN_ESTADOS, 4].map((id) => <option key={id} value={id}>{estadoPedidoDe(s, id).nombre_estado}</option>)}</select>
          <input type="date" value={desde} onChange={(e) => setDesde(e.target.value)} aria-label="Desde" />
          <input type="date" value={hasta} onChange={(e) => setHasta(e.target.value)} aria-label="Hasta" />
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>N° pedido</th><th>Cliente</th><th>Fecha</th><th>Responsable</th><th>Método de pago</th><th>Total</th><th>Estado</th><th>Comprobante</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((p) => {
                const resp = buscarPorId(s.usuario, 'id_usuario', p.id_usuario)
                return (
                  <tr key={p.id_pedido}>
                    <td><strong>{codigoPedido(p.id_pedido)}</strong></td><td>{clienteNombre(p)}</td><td>{fecha(p.fecha_pedido)}</td>
                    <td>{resp ? `${resp.primer_nombre} ${resp.primer_apellido}` : <em className="muted">Sin asignar</em>}</td><td>{p.metodo_pago}</td>
                    <td><strong>{money(totalPedido(s, p.id_pedido).total)}</strong></td><td><StatusBadge label={estadoPedidoDe(s, p.id_estado_pedido).nombre_estado} /></td>
                    <td><span className={`receipt-status ${p.comprobante_pago ? 'uploaded' : ''}`}>{p.comprobante_pago ? 'Adjunto' : 'Pendiente'}</span></td>
                    <td className="table-actions">
                      <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', id: p.id_pedido })} />
                      {can('Pedidos', 'Editar') && p.id_estado_pedido === 1 && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', id: p.id_pedido })} />}
                      {can('Pedidos', 'Cambiar estado') && transicionesPedido(p.id_estado_pedido).length > 0 && <BotonAccion titulo="Cambiar estado" icono="refresh" onClick={() => setModal({ tipo: 'estado', id: p.id_pedido })} />}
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
      {modal?.tipo === 'form' && <FormularioPedido s={s} datos={datos} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && <DetallePedido s={s} id={modal.id} onClose={() => setModal(null)} />}
      {modal?.tipo === 'estado' && <CambiarEstado s={s} id={modal.id} datos={datos} onClose={() => setModal(null)} avisar={avisar} />}
    </>
  )
}

export function DetallePedido({ s, id, onClose }) {
  const avisar = useAviso()
  const p = buscarPorId(s.pedido, 'id_pedido', id)
  const estado = estadoPedidoDe(s, p.id_estado_pedido).nombre_estado
  const cliente = clienteDe(s, p.id_cliente)
  const resp = buscarPorId(s.usuario, 'id_usuario', p.id_usuario)
  const t = totalPedido(s, id)
  const devs = s.detalle_devolucion.filter((d) => d.id_pedido === id)
  const [comprobante, setComprobante] = useState(null)
  const [cargandoComprobante, setCargandoComprobante] = useState(false)
  useEffect(() => () => {
    if (comprobante?.url) URL.revokeObjectURL(comprobante.url)
  }, [comprobante])
  const verComprobante = async () => {
    setCargandoComprobante(true)
    try {
      const archivo = await apiBlobRequest(`/pedidos/${id}/comprobante`)
      setComprobante({ url: URL.createObjectURL(archivo), tipo: archivo.type })
    } catch (error) {
      avisar(error.message, 'error')
    } finally {
      setCargandoComprobante(false)
    }
  }
  return (
    <Modal title={`Pedido ${codigoPedido(id)}`} detalle icono="truck" descripcion="Resumen del pedido, su estado y los productos asociados." ancho="ancho" onClose={onClose} acciones={<Button kind="ghost" onClick={onClose}>Cerrar</Button>}>
      <Detalle filas={[['Cliente', nombreCompleto(cliente)], ['Documento', `${cliente.tipo_documento} ${cliente.documento}`], ['Fecha del pedido', fecha(p.fecha_pedido)], ['Fecha de entrega', p.fecha_entrega ? fecha(p.fecha_entrega) : 'Sin entregar'],
        ['Dirección de envío', p.direccion_envio], ['Método de pago', p.metodo_pago], ['Responsable', resp ? nombreCompleto(resp) : 'Sin asignar'], ['Estado', estado],
        ['Existencias', p.stock_descontado === false ? (estado === 'Cancelado' ? 'No se descontaron' : 'Se descuentan al aprobar el pedido') : 'Descontadas']]} />
      {estado === 'Cancelado' ? <div className="status-alert status-alert-danger"><Icon name="close" /><span><strong>Pedido cancelado</strong></span></div> : <ProgressLine actual={estado} />}
      <div className="md-table solo-lectura">
        <div className="md-row md-head"><span>Producto</span><span>Cantidad</span><span>Precio unitario</span><span>IVA %</span><span>Subtotal</span></div>
        {lineasPedido(s, id).map((l) => <div className="md-row" key={l.id_producto}><span>{productoDe(s, l.id_producto)?.nombre}</span><span>{l.cantidad}</span><span>{money(l.precio_unitario)}</span><span>{l.iva_producto}</span><strong>{money(l.cantidad * l.precio_unitario)}</strong></div>)}
      </div>
      <div className="md-totales"><div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div><div><span>IVA</span><strong>{money(t.iva)}</strong></div><div className="md-total"><span>Total</span><strong>{money(t.total)}</strong></div></div>
      <section className="pedido-comprobante">
        <div className="pedido-comprobante-head">
          <div><Icon name="receipt" size={20} /><span><strong>Comprobante de pago</strong><small>{p.comprobante_pago ? 'Adjunto por el cliente' : 'El cliente aún no ha adjuntado un archivo'}</small></span></div>
          {p.comprobante_pago && <Button kind="secondary" disabled={cargandoComprobante} onClick={verComprobante}>{cargandoComprobante ? 'Cargando…' : comprobante ? 'Actualizar vista' : 'Ver comprobante'}</Button>}
        </div>
        {comprobante && (
          <div className="pedido-comprobante-preview">
            {comprobante.tipo === 'application/pdf'
              ? <iframe title="Comprobante de pago" src={comprobante.url} />
              : <img src={comprobante.url} alt="Comprobante de pago" />}
          </div>
        )}
      </section>
      {devs.length > 0 && (
        <div className="return-list"><h3>Devoluciones del pedido</h3>
          {devs.map((d) => <article key={d.id_detalle_devolucion}><div><strong>{productoDe(s, d.id_producto)?.nombre}</strong><span>{fecha(d.fecha_devolucion)} · {d.motivo} · Cantidad: {d.cantidad}</span></div><StatusBadge label={d.estado} /></article>)}
        </div>
      )}
    </Modal>
  )
}

function CambiarEstado({ s, id, datos, onClose, avisar }) {
  const p = buscarPorId(s.pedido, 'id_pedido', id)
  const permitidos = transicionesPedido(p.id_estado_pedido)
  const [nuevo, setNuevo] = useState(String(permitidos[0]))
  const [responsable, setResponsable] = useState(String(p.id_usuario || (datos.cuenta.id_usuario ?? '')))
  const guardar = async () => {
    if (String(p.id_usuario || '') !== responsable) {
      const a = await asignarResponsablePedido(id, responsable)
      if (!a.ok) return avisar(a.mensaje, 'error')
    }
    const r = await cambiarEstadoPedido(id, Number(nuevo))
    if (!r.ok) return avisar(r.mensaje, 'error')
    avisar(`Pedido ${codigoPedido(id)}: ${estadoPedidoDe(s, Number(nuevo)).nombre_estado}`)
    onClose()
  }
  return (
    <Modal title={`Cambiar estado · ${codigoPedido(id)}`} onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button kind={nuevo === '4' ? 'danger' : 'primary'} onClick={guardar}>{nuevo === '4' ? 'Cancelar pedido' : 'Guardar'}</Button></>}>
      <p>Estado actual: <StatusBadge label={estadoPedidoDe(s, p.id_estado_pedido).nombre_estado} /></p>
      <div className="form-grid">
        <Seleccion label="Nuevo estado" required value={nuevo} onChange={(e) => setNuevo(e.target.value)} placeholder="Selecciona" opciones={permitidos.map((x) => ({ valor: x, texto: estadoPedidoDe(s, x).nombre_estado }))} />
        <Seleccion label="Responsable del pedido" value={responsable} onChange={(e) => setResponsable(e.target.value)} placeholder="Sin asignar" opciones={s.usuario.filter((u) => u.estado === 'Activo').map((u) => ({ valor: u.id_usuario, texto: nombreCompleto(u) }))} />
      </div>
      {p.stock_descontado === false
        ? <div className="prototype-note">{nuevo === '4'
          ? 'Este pedido de la tienda aún no ha descontado existencias: cancelarlo no cambia el stock.'
          : `Al aprobarlo se descontarán de la existencia ${lineasPedido(s, id).reduce((n, l) => n + l.cantidad, 0)} unidad(es). Si ya no alcanzan, el sistema no lo dejará aprobar.`}</div>
        : nuevo === '4' && <div className="prototype-note">Al cancelar, las unidades del pedido regresan a la existencia.</div>}
    </Modal>
  )
}

function FormularioPedido({ s, datos, id, onClose, avisar }) {
  const original = id ? buscarPorId(s.pedido, 'id_pedido', id) : null
  const [f, setF] = useState({
    id_cliente: original ? String(original.id_cliente) : '', id_estado_pedido: original ? String(original.id_estado_pedido) : '3',
    metodo_pago: original?.metodo_pago || 'Efectivo', direccion_envio: original?.direccion_envio || '',
    id_usuario: original ? String(original.id_usuario || '') : String(datos.cuenta.id_usuario || ''),
  })
  const [lineas, setLineas] = useState(
    original ? lineasPedido(s, id).map((l) => ({ id_producto: String(l.id_producto), cantidad: String(l.cantidad), precio_unitario: String(l.precio_unitario), iva_producto: String(l.iva_producto) }))
      : [{ id_producto: '', cantidad: '1', precio_unitario: '', iva_producto: String(IVA_POR_DEFECTO) }],
  )
  const [errores, setErrores] = useState({})
  const cambiar = (c, v) => {
    const extra = c === 'id_cliente' && !original && v ? { direccion_envio: `${clienteDe(s, Number(v)).direccion}, ${clienteDe(s, Number(v)).municipio}` } : {}
    setF({ ...f, [c]: v, ...extra })
    setErrores({ ...errores, [c]: '' })
  }
  const guardar = async () => {
    const errs = { ...soloErrores({ id_cliente: requerido(f.id_cliente, 'El cliente'), metodo_pago: requerido(f.metodo_pago, 'El método de pago'), direccion_envio: requerido(f.direccion_envio, 'La dirección') }), ...validarLineas(s, lineas, 'pedido') }
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarPedido({ id_pedido: id, ...f, lineas })
    if (!r.ok) return setErrores({ lineas: r.mensaje })
    avisar(id ? 'Pedido actualizado' : `Pedido ${codigoPedido(r.dato)} registrado`)
    onClose()
  }
  return (
    <Modal title={id ? `Editar pedido ${codigoPedido(id)}` : 'Registrar pedido'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar pedido</Button></>}>
      <div className="form-grid">
        <Seleccion label="Cliente" required value={f.id_cliente} onChange={(e) => cambiar('id_cliente', e.target.value)} opciones={s.cliente.filter((c) => c.estado === 'Activo' || String(c.id_cliente) === f.id_cliente).map((c) => ({ valor: c.id_cliente, texto: `${nombreCompleto(c)} · ${c.documento}` }))} error={errores.id_cliente} />
        <Seleccion label="Estado inicial" required value={f.id_estado_pedido} onChange={(e) => cambiar('id_estado_pedido', e.target.value)} opciones={ORDEN_ESTADOS.map((id) => ({ valor: id, texto: estadoPedidoDe(s, id).nombre_estado }))} />
        <Seleccion label="Método de pago" required value={f.metodo_pago} onChange={(e) => cambiar('metodo_pago', e.target.value)} opciones={METODOS_PAGO.map((m) => ({ valor: m, texto: m }))} error={errores.metodo_pago} />
        <Seleccion label="Responsable" value={f.id_usuario} onChange={(e) => cambiar('id_usuario', e.target.value)} placeholder="Sin asignar" opciones={s.usuario.filter((u) => u.estado === 'Activo').map((u) => ({ valor: u.id_usuario, texto: nombreCompleto(u) }))} />
        <Entrada wide label="Dirección de envío o entrega" required value={f.direccion_envio} onChange={(e) => cambiar('direccion_envio', e.target.value)} error={errores.direccion_envio} />
      </div>
      <EditorLineas s={s} lineas={lineas} setLineas={(v) => { setLineas(v); setErrores((e) => Object.fromEntries(Object.entries(e).filter(([k]) => !/^l/.test(k)))) }} modo="pedido" errores={errores} />
    </Modal>
  )
}
