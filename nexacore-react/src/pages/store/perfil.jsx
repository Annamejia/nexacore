// Mi cuenta (perfil Cliente): datos personales, pedidos, seguimiento, historial y devoluciones.
import { useState } from 'react'
import Image from '../../components/Image'
import { Icon, Button, StatusBadge, ProgressLine, SectionTitle, Entrada, Seleccion, AreaTexto, money, fecha, useAviso } from '../../components/ui'
import { actualizarDatosCliente, registrarDevolucion, devueltoDe, lineasPedido, totalPedido, estadoPedidoDe, productoDe, imagenPrincipal, codigoPedido, nombreCompleto, MUNICIPIOS } from '../../lib/db.js'
import { nombreValido, telefonoValido, requerido, soloErrores, enteroPositivo } from '../../lib/validators.js'

const OPCIONES = ['Mis datos', 'Mis pedidos', 'Seguimiento de pedido', 'Historial de compras', 'Devoluciones']

export function Perfil({ s, datos, onLogout, pestanaInicial, pedidoInicial }) {
  const avisar = useAviso()
  const cliente = datos.cuenta
  const [pestana, setPestana] = useState(pestanaInicial || 'Mis pedidos')
  const [pedidoId, setPedidoId] = useState(pedidoInicial || null)
  const [menuAbierto, setMenuAbierto] = useState(false)
  const misPedidos = s.pedido.filter((p) => p.id_cliente === cliente.id_cliente).sort((a, b) => new Date(b.fecha_pedido) - new Date(a.fecha_pedido))
  const verPedido = (id) => { setPedidoId(id); setPestana('Seguimiento de pedido') }

  return (
    <main className="container page profile-page">
      <div className="profile-head">
        <div className="avatar">{datos.iniciales}</div>
        <div>
          <span>MI CUENTA</span>
          <h1>Hola, {cliente.primer_nombre}</h1>
          <p>Gestiona tu información y consulta tus compras.</p>
        </div>
        <Button kind="secondary" onClick={() => setPestana('Mis datos')}><Icon name="edit" size={16} /> Editar perfil</Button>
      </div>
      <button className="profile-menu-toggle" onClick={() => setMenuAbierto(!menuAbierto)}><Icon name="menu" size={18} /> Menú de mi cuenta</button>
      <div className="profile-layout">
        <aside className={menuAbierto ? 'profile-nav open' : 'profile-nav'}>
          <div className="profile-nav-links">
            {OPCIONES.map((item) => (
              <button className={pestana === item ? 'active' : ''} key={item} onClick={() => { setPestana(item); setMenuAbierto(false) }}>
                {item}
                <Icon name={item === 'Historial de compras' ? 'history' : 'chevron'} size={16} />
              </button>
            ))}
          </div>
          <div className="profile-user">
            <div className="mini-avatar">{datos.iniciales}</div>
            <span><strong>{datos.nombre}</strong><small>Cliente</small></span>
          </div>
          <button className="logout-item" onClick={onLogout}><Icon name="logout" size={17} /> Cerrar sesión</button>
        </aside>
        <section className="profile-content">
          {pestana === 'Mis datos' && <MisDatos cliente={cliente} avisar={avisar} />}
          {pestana === 'Mis pedidos' && (
            <ListaPedidos s={s} titulo="Mis pedidos" etiqueta="PEDIDOS" pedidos={misPedidos.filter((p) => [1, 2].includes(p.id_estado_pedido))} vacio="No tienes pedidos en curso." verPedido={verPedido} />
          )}
          {pestana === 'Historial de compras' && (
            <ListaPedidos s={s} titulo="Historial de compras" etiqueta="COMPRAS" pedidos={misPedidos} vacio="Aún no has realizado compras." verPedido={verPedido} />
          )}
          {pestana === 'Seguimiento de pedido' && <Seguimiento s={s} pedido={misPedidos.find((p) => p.id_pedido === pedidoId) || misPedidos[0]} />}
          {pestana === 'Devoluciones' && <Devoluciones s={s} cliente={cliente} misPedidos={misPedidos} avisar={avisar} />}
        </section>
      </div>
    </main>
  )
}

function MisDatos({ cliente, avisar }) {
  const [editando, setEditando] = useState(false)
  const [f, setF] = useState({ ...cliente })
  const [errores, setErrores] = useState({})
  const cambiar = (c, v) => { setF({ ...f, [c]: v }); setErrores({ ...errores, [c]: '' }) }
  const guardar = async () => {
    const errs = soloErrores({
      primer_nombre: nombreValido(f.primer_nombre, 'El primer nombre'), segundo_nombre: nombreValido(f.segundo_nombre, 'El segundo nombre', false),
      primer_apellido: nombreValido(f.primer_apellido, 'El primer apellido'), segundo_apellido: nombreValido(f.segundo_apellido, 'El segundo apellido', false),
      telefono: telefonoValido(f.telefono), departamento: requerido(f.departamento, 'El departamento'), municipio: requerido(f.municipio, 'El municipio'), direccion: requerido(f.direccion, 'La dirección'),
    })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await actualizarDatosCliente(cliente.id_cliente, f)
    if (!r.ok) return avisar(r.mensaje, 'error')
    setEditando(false)
    avisar('Datos guardados correctamente')
  }
  const cancelar = () => { setF({ ...cliente }); setErrores({}); setEditando(false) }
  const e = !editando
  return (
    <div className="account-form">
      <SectionTitle eyebrow="INFORMACIÓN PERSONAL" title="Mis datos" />
      <div className="form-grid">
        <Entrada label="Documento" value={`${cliente.tipo_documento} ${cliente.documento}`} disabled readOnly />
        <Entrada label="Correo" value={cliente.correo} disabled readOnly />
        <Entrada label="Primer nombre" required value={f.primer_nombre} disabled={e} onChange={(x) => cambiar('primer_nombre', x.target.value)} error={errores.primer_nombre} />
        <Entrada label="Segundo nombre" value={f.segundo_nombre} disabled={e} onChange={(x) => cambiar('segundo_nombre', x.target.value)} error={errores.segundo_nombre} />
        <Entrada label="Primer apellido" required value={f.primer_apellido} disabled={e} onChange={(x) => cambiar('primer_apellido', x.target.value)} error={errores.primer_apellido} />
        <Entrada label="Segundo apellido" value={f.segundo_apellido} disabled={e} onChange={(x) => cambiar('segundo_apellido', x.target.value)} error={errores.segundo_apellido} />
        <Entrada label="Teléfono" required value={f.telefono} disabled={e} onChange={(x) => cambiar('telefono', x.target.value)} error={errores.telefono} />
        <Entrada label="Departamento" required value={f.departamento} disabled={e} onChange={(x) => cambiar('departamento', x.target.value)} error={errores.departamento} />
        <Seleccion label="Municipio" required value={f.municipio} disabled={e} onChange={(x) => cambiar('municipio', x.target.value)} opciones={MUNICIPIOS.map((m) => ({ valor: m, texto: m }))} error={errores.municipio} />
        <Entrada label="Dirección" required value={f.direccion} disabled={e} onChange={(x) => cambiar('direccion', x.target.value)} error={errores.direccion} />
      </div>
      <div className="form-actions">
        {editando ? (
          <>
            <Button kind="ghost" onClick={cancelar}>Cancelar</Button>
            <Button onClick={guardar}>Guardar cambios</Button>
          </>
        ) : (
          <Button kind="secondary" onClick={() => setEditando(true)}>Editar</Button>
        )}
      </div>
    </div>
  )
}

function ListaPedidos({ s, titulo, etiqueta, pedidos, vacio, verPedido }) {
  return (
    <div>
      <SectionTitle eyebrow={etiqueta} title={titulo} />
      {pedidos.length === 0 ? (
        <div className="profile-placeholder"><Icon name="cart" size={32} /><p>{vacio}</p></div>
      ) : (
        <div className="history-cards">
          {pedidos.map((p) => (
            <article key={p.id_pedido}>
              <div><strong>{codigoPedido(p.id_pedido)}</strong><span>{fecha(p.fecha_pedido)}</span></div>
              <b>{money(totalPedido(s, p.id_pedido).total)}</b>
              <StatusBadge label={estadoPedidoDe(s, p.id_estado_pedido).nombre_estado} />
              <Button kind="ghost" onClick={() => verPedido(p.id_pedido)}>Ver seguimiento</Button>
            </article>
          ))}
        </div>
      )}
    </div>
  )
}

function Seguimiento({ s, pedido }) {
  if (!pedido) return <div className="profile-placeholder"><Icon name="truck" size={32} /><p>Aún no tienes pedidos para hacer seguimiento.</p></div>
  const estado = estadoPedidoDe(s, pedido.id_estado_pedido).nombre_estado
  const t = totalPedido(s, pedido.id_pedido)
  return (
    <>
      <SectionTitle eyebrow="SEGUIMIENTO" title={`Pedido ${codigoPedido(pedido.id_pedido)}`} />
      <div className="order-overview">
        <div><span>Fecha del pedido</span><strong>{fecha(pedido.fecha_pedido)}</strong></div>
        <div><span>Fecha de entrega</span><strong>{pedido.fecha_entrega ? fecha(pedido.fecha_entrega) : 'Aún no disponible'}</strong></div>
        <div><span>Estado</span><StatusBadge label={estado} /></div>
      </div>
      {estado === 'Cancelado' ? (
        <div className="status-alert status-alert-danger"><Icon name="close" /><span><strong>Pedido cancelado</strong>Este pedido ya no se despachará.</span></div>
      ) : (
        <ProgressLine actual={estado} />
      )}
      {lineasPedido(s, pedido.id_pedido).map((l) => {
        const p = productoDe(s, l.id_producto)
        return (
          <div className="ordered-product" key={l.id_producto}>
            <Image src={imagenPrincipal(s, l.id_producto)} alt={p.nombre} width={70} height={60} />
            <div><span>{l.cantidad} {l.cantidad === 1 ? 'unidad' : 'unidades'} × {money(l.precio_unitario)}</span><h3>{p.nombre}</h3></div>
            <strong>{money(l.cantidad * l.precio_unitario)}</strong>
          </div>
        )
      })}
      <div className="review-list">
        <div><span>Dirección de envío</span><strong>{pedido.direccion_envio}</strong></div>
        <div><span>Método de pago</span><strong>{pedido.metodo_pago}</strong></div>
        <div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div>
        <div><span>IVA</span><strong>{money(t.iva)}</strong></div>
      </div>
      <div className="purchase-summary"><span>Resumen de compra</span><strong>Total: {money(t.total)}</strong></div>
    </>
  )
}

function Devoluciones({ s, cliente, misPedidos, avisar }) {
  const entregados = misPedidos.filter((p) => p.id_estado_pedido === 3)
  const [f, setF] = useState({ id_pedido: '', id_producto: '', cantidad: '1', motivo: '' })
  const [errores, setErrores] = useState({})
  const [detalle, setDetalle] = useState(null)
  const cambiar = (c, v) => { setF({ ...f, [c]: v, ...(c === 'id_pedido' ? { id_producto: '' } : {}) }); setErrores({ ...errores, [c]: '' }) }
  const lineas = f.id_pedido ? lineasPedido(s, Number(f.id_pedido)) : []
  const disponible = (l) => l.cantidad - devueltoDe(s, l.id_pedido, l.id_producto)
  const enviar = async () => {
    const errs = soloErrores({
      id_pedido: requerido(f.id_pedido, 'El pedido'), id_producto: requerido(f.id_producto, 'El producto'),
      cantidad: enteroPositivo(f.cantidad, 'La cantidad'), motivo: requerido(f.motivo, 'El motivo'),
    })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await registrarDevolucion(f)
    if (!r.ok) return avisar(r.mensaje, 'error')
    setF({ id_pedido: '', id_producto: '', cantidad: '1', motivo: '' })
    avisar('Solicitud registrada con estado Pendiente')
  }
  const idsMios = new Set(misPedidos.map((p) => p.id_pedido))
  const solicitudes = s.detalle_devolucion.filter((d) => idsMios.has(d.id_pedido)).sort((a, b) => new Date(b.fecha_devolucion) - new Date(a.fecha_devolucion))
  return (
    <div className="account-form">
      <SectionTitle eyebrow="POSVENTA" title="Solicitar devolución" />
      {entregados.length === 0 ? (
        <div className="prototype-note">Solo puedes solicitar devoluciones de pedidos Entregados. Aún no tienes ninguno.</div>
      ) : (
        <>
          <div className="form-grid">
            <Seleccion label="Pedido" required value={f.id_pedido} onChange={(e) => cambiar('id_pedido', e.target.value)} opciones={entregados.map((p) => ({ valor: p.id_pedido, texto: `${codigoPedido(p.id_pedido)} · ${fecha(p.fecha_pedido)}` }))} error={errores.id_pedido} />
            <Seleccion label="Producto" required value={f.id_producto} onChange={(e) => cambiar('id_producto', e.target.value)} placeholder={f.id_pedido ? 'Selecciona un producto' : 'Primero elige el pedido'} opciones={lineas.map((l) => ({ valor: l.id_producto, texto: `${productoDe(s, l.id_producto).nombre} (puedes devolver ${disponible(l)})` }))} error={errores.id_producto} />
            <Entrada label="Cantidad" required type="number" min="1" value={f.cantidad} onChange={(e) => cambiar('cantidad', e.target.value)} error={errores.cantidad} />
            <AreaTexto wide label="Motivo" required value={f.motivo} onChange={(e) => cambiar('motivo', e.target.value)} placeholder="Describe el motivo de la devolución" error={errores.motivo} />
          </div>
          <div className="form-actions"><Button onClick={enviar}>Solicitar devolución</Button></div>
        </>
      )}
      <div className="return-list">
        <h3>Mis solicitudes</h3>
        {solicitudes.length === 0 && <p className="muted">Todavía no has solicitado devoluciones.</p>}
        {solicitudes.map((d) => (
          <article key={d.id_detalle_devolucion}>
            <div>
              <strong>{codigoPedido(d.id_pedido)} · {productoDe(s, d.id_producto).nombre}</strong>
              <span>{fecha(d.fecha_devolucion)} · {d.motivo} · Cantidad: {d.cantidad}</span>
            </div>
            <StatusBadge label={d.estado} />
            <Button kind="ghost" onClick={() => setDetalle(detalle === d.id_detalle_devolucion ? null : d.id_detalle_devolucion)}>Ver solicitud</Button>
            {detalle === d.id_detalle_devolucion && (
              <div className="return-detail">
                {d.estado === 'Rechazada' ? (
                  <div className="status-alert status-alert-danger"><Icon name="close" /><span><strong>Solicitud rechazada</strong>La solicitud no cumple las condiciones de devolución.</span></div>
                ) : (
                  <ProgressLine actual={d.estado} tipo="devolucion" />
                )}
                <p>Monto a favor: <strong>{money(d.monto_favor)}</strong></p>
              </div>
            )}
          </article>
        ))}
      </div>
    </div>
  )
}
