// Clientes — CRUD de la tabla cliente + Historial de transacciones (privilegio "Consultar historial").
import { useState } from 'react'
import { Modal, Confirmar, Button, Entrada, Seleccion, Contrasena, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, money, fecha, useAviso } from '../../components/ui'
import { guardarCliente, cambiarEstadoCliente, totalPedido, codigoPedido, estadoPedidoDe, nombreCompleto, clienteDe, ESTADOS_PEDIDO, TIPOS_DOCUMENTO, MUNICIPIOS } from '../../lib/db.js'
import { validarRegistro, requerido, telefonoValido, correoValido, nombreValido, documentoValido, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'
import { DetallePedido } from './pedidos.jsx'

export function Clientes({ go }) {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [estado, setEstado] = useState('')
  const [municipio, setMunicipio] = useState('')
  const [modal, setModal] = useState(null)
  const filas = s.cliente
    .filter((c) => (`${nombreCompleto(c)} ${c.documento} ${c.correo}`).toLowerCase().includes(busqueda.toLowerCase()) && (!estado || c.estado === estado) && (!municipio || c.municipio === municipio))
    .sort((a, b) => nombreCompleto(a).localeCompare(nombreCompleto(b)))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="RELACIÓN CON CLIENTES" titulo="Clientes" descripcion="Datos de contacto y entrega de los clientes registrados." accion={can('Clientes', 'Registrar') ? 'Registrar cliente' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por nombre, documento o correo...">
          <select value={municipio} onChange={(e) => setMunicipio(e.target.value)} aria-label="Municipio"><option value="">Todos los municipios</option>{[...new Set(s.cliente.map((c) => c.municipio))].sort().map((m) => <option key={m}>{m}</option>)}</select>
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option><option>Activo</option><option>Inactivo</option></select>
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Documento</th><th>Nombre completo</th><th>Correo</th><th>Teléfono</th><th>Municipio</th><th>Dirección</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((c) => (
                <tr key={c.id_cliente}>
                  <td>{c.tipo_documento} {c.documento}</td><td><strong>{nombreCompleto(c)}</strong></td><td>{c.correo}</td><td>{c.telefono}</td><td>{c.municipio}</td><td>{c.direccion}</td><td><StatusBadge label={c.estado} /></td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', fila: c })} />
                    {can('Clientes', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', fila: c })} />}
                    {can('Clientes', 'Consultar historial') && <BotonAccion titulo="Historial de transacciones" icono="receipt" onClick={() => go('admin-historial', { cliente: c.id_cliente })} />}
                    {can('Clientes', 'Cambiar estado') && <BotonAccion titulo="Cambiar estado" icono="refresh" peligro onClick={() => setModal({ tipo: 'estado', fila: c })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={8}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {modal?.tipo === 'form' && <FormularioCliente fila={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && (
        <Modal title="Detalle del cliente" detalle icono="user" descripcion="Información general del cliente registrado en el sistema." ancho="ancho" onClose={() => setModal(null)} acciones={<Button kind="ghost" onClick={() => setModal(null)}>Cerrar</Button>}>
          <Detalle filas={[['Tipo de documento', modal.fila.tipo_documento], ['Documento', modal.fila.documento], ['Primer nombre', modal.fila.primer_nombre], ['Segundo nombre', modal.fila.segundo_nombre], ['Primer apellido', modal.fila.primer_apellido], ['Segundo apellido', modal.fila.segundo_apellido], ['Correo', modal.fila.correo], ['Teléfono', modal.fila.telefono], ['Departamento', modal.fila.departamento], ['Municipio', modal.fila.municipio], ['Dirección', modal.fila.direccion], ['Estado', modal.fila.estado]]} />
        </Modal>
      )}
      {modal?.tipo === 'estado' && <Confirmar title="Cambiar estado del cliente" mensaje={`«${nombreCompleto(modal.fila)}» pasará a ${modal.fila.estado === 'Activo' ? 'Inactivo y no podrá iniciar sesión' : 'Activo'}.`} onClose={() => setModal(null)} onConfirm={async () => { const r = await cambiarEstadoCliente(modal.fila.id_cliente); r.ok ? avisar('Estado actualizado') : avisar(r.mensaje, 'error'); setModal(null) }} />}
    </>
  )
}

function FormularioCliente({ fila, onClose, avisar }) {
  const [f, setF] = useState({
    tipo_documento: fila?.tipo_documento || 'CC', documento: fila?.documento || '', primer_nombre: fila?.primer_nombre || '', segundo_nombre: fila?.segundo_nombre || '',
    primer_apellido: fila?.primer_apellido || '', segundo_apellido: fila?.segundo_apellido || '', correo: fila?.correo || '', telefono: fila?.telefono || '',
    departamento: fila?.departamento || 'Antioquia', municipio: fila?.municipio || '', direccion: fila?.direccion || '', password: '', confirmar: '',
  })
  const [errores, setErrores] = useState({})
  const cambiar = (c, v) => { setF({ ...f, [c]: v }); setErrores({ ...errores, [c]: '' }) }
  const guardar = async () => {
    let errs
    if (fila) {
      errs = soloErrores({ documento: documentoValido(f.documento), primer_nombre: nombreValido(f.primer_nombre, 'El primer nombre'), segundo_nombre: nombreValido(f.segundo_nombre, 'El segundo nombre', false), primer_apellido: nombreValido(f.primer_apellido, 'El primer apellido'), segundo_apellido: nombreValido(f.segundo_apellido, 'El segundo apellido', false), correo: correoValido(f.correo), telefono: telefonoValido(f.telefono), departamento: requerido(f.departamento, 'El departamento'), municipio: requerido(f.municipio, 'El municipio'), direccion: requerido(f.direccion, 'La dirección') })
    } else errs = validarRegistro(f, { esCliente: true })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarCliente({ id_cliente: fila?.id_cliente, ...f })
    if (!r.ok) return setErrores({ correo: r.mensaje })
    avisar(fila ? 'Cliente actualizado' : 'Cliente registrado')
    onClose()
  }
  return (
    <Modal title={fila ? 'Editar cliente' : 'Registrar cliente'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Seleccion label="Tipo de documento" required value={f.tipo_documento} onChange={(e) => cambiar('tipo_documento', e.target.value)} opciones={TIPOS_DOCUMENTO.map((x) => ({ valor: x, texto: x }))} />
        <Entrada label="Documento" required value={f.documento} onChange={(e) => cambiar('documento', e.target.value)} inputMode="numeric" error={errores.documento} />
        <Entrada label="Primer nombre" required value={f.primer_nombre} onChange={(e) => cambiar('primer_nombre', e.target.value)} error={errores.primer_nombre} />
        <Entrada label="Segundo nombre" value={f.segundo_nombre} onChange={(e) => cambiar('segundo_nombre', e.target.value)} error={errores.segundo_nombre} />
        <Entrada label="Primer apellido" required value={f.primer_apellido} onChange={(e) => cambiar('primer_apellido', e.target.value)} error={errores.primer_apellido} />
        <Entrada label="Segundo apellido" value={f.segundo_apellido} onChange={(e) => cambiar('segundo_apellido', e.target.value)} error={errores.segundo_apellido} />
        <Entrada label="Correo" required type="email" value={f.correo} onChange={(e) => cambiar('correo', e.target.value)} error={errores.correo} />
        <Entrada label="Teléfono" required value={f.telefono} onChange={(e) => cambiar('telefono', e.target.value)} inputMode="numeric" error={errores.telefono} />
        <Entrada label="Departamento" required value={f.departamento} onChange={(e) => cambiar('departamento', e.target.value)} error={errores.departamento} />
        <Seleccion label="Municipio" required value={f.municipio} onChange={(e) => cambiar('municipio', e.target.value)} opciones={[...new Set([...MUNICIPIOS, f.municipio].filter(Boolean))].map((m) => ({ valor: m, texto: m }))} error={errores.municipio} />
        <Entrada wide label="Dirección" required value={f.direccion} onChange={(e) => cambiar('direccion', e.target.value)} error={errores.direccion} />
        {!fila && (<><Contrasena label="Contraseña inicial" value={f.password} onChange={(e) => cambiar('password', e.target.value)} error={errores.password} /><Contrasena label="Confirmar contraseña" value={f.confirmar} onChange={(e) => cambiar('confirmar', e.target.value)} error={errores.confirmar} /></>)}
      </div>
    </Modal>
  )
}

// Historial de transacciones de un cliente (pedidos, detalle y devoluciones asociadas)
export function HistorialCliente({ idCliente, go }) {
  const { s } = useAdmin()
  const [estado, setEstado] = useState('')
  const [desde, setDesde] = useState('')
  const [hasta, setHasta] = useState('')
  const [ver, setVer] = useState(null)
  const c = clienteDe(s, idCliente)
  if (!c) return null
  const pedidos = s.pedido.filter((p) => p.id_cliente === idCliente).sort((a, b) => new Date(b.fecha_pedido) - new Date(a.fecha_pedido))
  const filas = pedidos.filter((p) => (!estado || p.id_estado_pedido === Number(estado)) && (!desde || new Date(p.fecha_pedido) >= new Date(`${desde}T00:00`)) && (!hasta || new Date(p.fecha_pedido) <= new Date(`${hasta}T23:59`)))
  const compras = pedidos.filter((p) => [2, 3].includes(p.id_estado_pedido))
  const pag = usePaginacion(filas, 6)
  return (
    <>
      <EncabezadoAdmin etiqueta="CLIENTES · HISTORIAL" titulo={nombreCompleto(c)} descripcion={`${c.tipo_documento} ${c.documento} · ${c.correo} · ${c.telefono} · ${c.direccion}, ${c.municipio}`} />
      <button className="back-link" onClick={() => go('admin-clientes')}>← Volver a clientes</button>
      <div className="stat-row">
        <div className="stat"><span>Pedidos</span><strong>{pedidos.length}</strong></div>
        <div className="stat"><span>Total comprado (En proceso y Entregados)</span><strong>{money(compras.reduce((a, p) => a + totalPedido(s, p.id_pedido).total, 0))}</strong></div>
        <div className="stat"><span>Última compra</span><strong>{pedidos[0] ? fecha(pedidos[0].fecha_pedido) : '—'}</strong></div>
      </div>
      <section className="panel listing-panel">
        <BarraHerramientas busqueda="" setBusqueda={() => {}} placeholder="Historial de transacciones">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option>{ESTADOS_PEDIDO.map((e) => <option key={e.id_estado_pedido} value={e.id_estado_pedido}>{e.nombre_estado}</option>)}</select>
          <input type="date" value={desde} onChange={(e) => setDesde(e.target.value)} aria-label="Desde" /><input type="date" value={hasta} onChange={(e) => setHasta(e.target.value)} aria-label="Hasta" />
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>N° pedido</th><th>Fecha</th><th>Estado</th><th>Método de pago</th><th>Total</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((p) => (
                <tr key={p.id_pedido}><td><strong>{codigoPedido(p.id_pedido)}</strong></td><td>{fecha(p.fecha_pedido)}</td><td><StatusBadge label={estadoPedidoDe(s, p.id_estado_pedido).nombre_estado} /></td><td>{p.metodo_pago}</td><td><strong>{money(totalPedido(s, p.id_pedido).total)}</strong></td>
                  <td className="table-actions"><BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setVer(p.id_pedido)} /></td></tr>
              ))}
              {!filas.length && <tr><td colSpan={6}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {ver && <DetallePedido s={s} id={ver} onClose={() => setVer(null)} />}
    </>
  )
}
