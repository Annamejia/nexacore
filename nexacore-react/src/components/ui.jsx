// Componentes reutilizables de la interfaz (botones, formularios, modal, tabla...).
// Usan las clases del diseño de Figma que están en styles.css.
import { createContext, useContext, useState, useCallback, useEffect } from 'react'
import spriteUrl from 'bootstrap-icons/bootstrap-icons.svg?url'
import Image from './Image'

// ---------- Utilidades de formato ----------
export const money = (valor) =>
  new Intl.NumberFormat('es-CO', { style: 'currency', currency: 'COP', maximumFractionDigits: 0 }).format(valor || 0)
export const fecha = (iso) =>
  iso ? new Intl.DateTimeFormat('es-CO', { day: 'numeric', month: 'short', year: 'numeric' }).format(new Date(iso)) : '—'
export const fechaHora = (iso) =>
  iso ? new Intl.DateTimeFormat('es-CO', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }).format(new Date(iso)) : '—'
export const hoyParaInput = () => new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 16)

// ---------- Íconos (Bootstrap Icons, sprite oficial) ----------
const iconos = {
  search: 'search', cart: 'cart3', user: 'person', sun: 'sun', moon: 'moon', arrow: 'arrow-right', chevron: 'chevron-right',
  'chevron-left': 'chevron-left', close: 'x-lg', menu: 'list', check: 'check-lg', truck: 'truck', shield: 'shield-check',
  headset: 'headset', refresh: 'arrow-repeat', grid: 'grid', box: 'box-seam', chart: 'bar-chart', users: 'people',
  edit: 'pencil', eye: 'eye', trash: 'trash', logout: 'box-arrow-right', history: 'clock-history', camera: 'camera',
  lock: 'lock', info: 'info-circle', plus: 'plus-lg', upload: 'cloud-upload', receipt: 'receipt', tag: 'tags',
  building: 'building', gear: 'gear', undo: 'arrow-counterclockwise', sliders: 'sliders', mail: 'envelope', phone: 'telephone',
}
export function Icon({ name, size = 20 }) {
  return (
    <svg width={size} height={size} viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">
      <use href={`${spriteUrl}#${iconos[name] || 'grid'}`} />
    </svg>
  )
}

export function Brand({ compact = false, onClick }) {
  return (
    <button className="brand" onClick={onClick} aria-label="Ir al inicio">
      <span className="brand-mark">
        <Image src="/nexacore-isotipo.png" alt="Isotipo N de NexaCore" width={44} height={44} priority unoptimized />
      </span>
      {!compact && (
        <span className="brand-name">
          Nexa<span>Core</span>
          <small>Conecta con el siguiente nivel</small>
        </span>
      )}
    </button>
  )
}

export function Button({ children, kind = 'primary', onClick, disabled, className = '', type = 'button', title }) {
  return (
    <button type={type} title={title} className={`button button-${kind} ${className}`} onClick={onClick} disabled={disabled}>
      {children}
    </button>
  )
}

// ---------- Estados ----------
const descripcionPedido = {
  Pendiente: 'Recibimos tu pedido y está en validación',
  Aprobada: 'Verificamos tu pago y aprobamos el pedido',
  'En proceso': 'Tu pedido se está preparando y despachando',
  Entregado: 'Tu pedido fue entregado',
  Cancelado: 'Este pedido fue cancelado',
}
const descripcionDevolucion = {
  Pendiente: 'Solicitud recibida, en espera de revisión',
  'En proceso': 'Estamos validando el estado del producto',
  Finalizada: 'Devolución resuelta; el inventario fue reingresado o ajustado',
  Rechazada: 'La solicitud no cumple las condiciones de devolución',
}
export function StatusBadge({ label }) {
  const peligro = ['Agotado', 'Cancelado', 'Rechazada', 'Anulada', 'Inactivo'].includes(label)
  const alerta = ['Pendiente', 'Stock bajo'].includes(label)
  const tono = peligro ? 'danger' : alerta ? 'warning' : ['En proceso', 'En tránsito'].includes(label) ? 'info' : 'success'
  return (
    <span className={`status status-${tono}`}>
      <i />
      {label}
    </span>
  )
}

export function ProgressLine({ actual, tipo = 'pedido' }) {
  const pasos = tipo === 'pedido' ? ['Pendiente', 'Aprobada', 'En proceso', 'Entregado'] : ['Pendiente', 'En proceso', 'Finalizada']
  const textos = tipo === 'pedido' ? descripcionPedido : descripcionDevolucion
  const indice = pasos.indexOf(actual)
  return (
    <div className="tracking">
      {pasos.map((paso, i) => (
        <div className={i < indice ? 'done' : i === indice ? 'current' : ''} key={paso}>
          <i>{i < indice ? <Icon name="check" size={15} /> : i + 1}</i>
          <span>
            <strong>{paso}</strong>
            <small>{i < indice ? 'Completado' : i === indice ? textos[paso] : 'Pendiente'}</small>
          </span>
        </div>
      ))}
    </div>
  )
}

// ---------- Paginación con flechas ----------
export function Pagination({ page = 1, pages = 1, onChange }) {
  return (
    <div className="pagination" aria-label="Paginación">
      <button className="page-arrow" disabled={page === 1} onClick={() => onChange?.(page - 1)} aria-label="Página anterior">
        <Icon name="chevron-left" size={16} />
      </button>
      {Array.from({ length: pages }, (_, i) => i + 1).map((n) => (
        <button key={n} className={page === n ? 'active' : ''} onClick={() => onChange?.(n)} aria-current={page === n ? 'page' : undefined}>
          {n}
        </button>
      ))}
      <button className="page-arrow" disabled={page === pages} onClick={() => onChange?.(page + 1)} aria-label="Página siguiente">
        <Icon name="chevron" size={16} />
      </button>
    </div>
  )
}

export function SectionTitle({ eyebrow, title, action, onAction }) {
  return (
    <div className="section-title">
      <div>
        {eyebrow && <span>{eyebrow}</span>}
        <h2>{title}</h2>
      </div>
      {action && (
        <button onClick={onAction}>
          {action} <Icon name="arrow" size={17} />
        </button>
      )}
    </div>
  )
}

// ---------- Formularios (con mensaje de error bajo cada campo) ----------
export function Campo({ label, error, wide, required, children, ayuda }) {
  return (
    <label className={`${wide ? 'wide' : ''} ${error ? 'has-error' : ''}`}>
      <span>
        {label}
        {required ? ' *' : ''}
      </span>
      {children}
      {ayuda && !error && <small className="field-help">{ayuda}</small>}
      {error && <em className="field-error">{error}</em>}
    </label>
  )
}
export function Entrada({ label, error, wide, required, ayuda, ...props }) {
  return (
    <Campo label={label} error={error} wide={wide} required={required} ayuda={ayuda}>
      <input {...props} aria-invalid={error ? 'true' : undefined} />
    </Campo>
  )
}
export function Seleccion({ label, error, wide, required, opciones, placeholder = 'Selecciona...', ...props }) {
  return (
    <Campo label={label} error={error} wide={wide} required={required}>
      <select {...props} aria-invalid={error ? 'true' : undefined}>
        <option value="">{placeholder}</option>
        {opciones.map((o) => (
          <option key={o.valor} value={o.valor}>
            {o.texto}
          </option>
        ))}
      </select>
    </Campo>
  )
}
export function AreaTexto({ label, error, wide, required, ...props }) {
  return (
    <Campo label={label} error={error} wide={wide} required={required}>
      <textarea rows={3} {...props} aria-invalid={error ? 'true' : undefined} />
    </Campo>
  )
}
export function Contrasena({ label, error, wide, ...props }) {
  const [visible, setVisible] = useState(false)
  return (
    <Campo label={label} error={error} wide={wide} required>
      <div className="password-field">
        <input type={visible ? 'text' : 'password'} aria-invalid={error ? 'true' : undefined} {...props} />
        <button type="button" onClick={() => setVisible(!visible)} aria-label={visible ? 'Ocultar contraseña' : 'Mostrar contraseña'}>
          <Icon name="eye" size={17} />
        </button>
      </div>
    </Campo>
  )
}
export function FormBlock({ title, subtitle, children }) {
  return (
    <div className="form-block">
      <h2>{title}</h2>
      <p>{subtitle}</p>
      {children}
    </div>
  )
}

// ---------- Modal ----------
export function Modal({ title, children, onClose, ancho, acciones, detalle = false, icono = 'info', descripcion }) {
  useEffect(() => {
    const tecla = (e) => e.key === 'Escape' && onClose()
    window.addEventListener('keydown', tecla)
    return () => window.removeEventListener('keydown', tecla)
  }, [onClose])
  return (
    <div className="modal-backdrop" onMouseDown={onClose}>
      <div className={`modal ${ancho === 'ancho' ? 'modal-wide' : ''} ${detalle ? 'modal-detail' : ''}`} role="dialog" aria-modal="true" aria-label={title} onMouseDown={(e) => e.stopPropagation()}>
        <div className={`modal-head ${detalle ? 'modal-detail-head' : ''}`}>
          {detalle && <div className="modal-detail-icon"><Icon name={icono} size={26} /></div>}
          <div className="modal-title-copy">
            <h2>{title}</h2>
            {detalle && <p>{descripcion || 'Información general registrada en el sistema.'}</p>}
          </div>
          <button onClick={onClose} aria-label="Cerrar">
            <Icon name="close" />
          </button>
        </div>
        <div className="modal-body">{children}</div>
        {(acciones || detalle) && (
          <div className="modal-actions">
            {detalle ? <Button onClick={onClose}><Icon name="close" size={15} /> Cerrar</Button> : acciones}
          </div>
        )}
      </div>
    </div>
  )
}

// Confirmación para acciones delicadas (anular, cambiar estado, eliminar...)
export function Confirmar({ title, mensaje, etiqueta = 'Confirmar', peligro, onConfirm, onClose, children }) {
  return (
    <Modal
      title={title}
      onClose={onClose}
      acciones={
        <>
          <Button kind="ghost" onClick={onClose}>Cancelar</Button>
          <Button kind={peligro ? 'danger' : 'primary'} onClick={onConfirm}>{etiqueta}</Button>
        </>
      }
    >
      <p>{mensaje}</p>
      {children}
    </Modal>
  )
}

// ---------- Avisos (toast) ----------
const ContextoAvisos = createContext(() => {})
export const useAviso = () => useContext(ContextoAvisos)
export function ProveedorAvisos({ children }) {
  const [aviso, setAviso] = useState(null)
  const avisar = useCallback((mensaje, tipo = 'ok') => setAviso({ mensaje, tipo, id: Date.now() }), [])
  useEffect(() => {
    if (!aviso) return
    const t = window.setTimeout(() => setAviso(null), 3800)
    return () => window.clearTimeout(t)
  }, [aviso])
  return (
    <ContextoAvisos.Provider value={avisar}>
      {children}
      {aviso && (
        <div className={`toast ${aviso.tipo === 'error' ? 'toast-error' : ''}`} role="status">
          <Icon name={aviso.tipo === 'error' ? 'info' : 'check'} size={17} /> {aviso.mensaje}
        </div>
      )}
    </ContextoAvisos.Provider>
  )
}

// ---------- Tabla con búsqueda y paginación ----------
export function usePaginacion(lista, porPagina = 8) {
  const [pagina, setPagina] = useState(1)
  const paginas = Math.max(1, Math.ceil(lista.length / porPagina))
  const actual = Math.min(pagina, paginas)
  return { pagina: actual, paginas, setPagina, visibles: lista.slice((actual - 1) * porPagina, actual * porPagina), total: lista.length, desde: lista.length ? (actual - 1) * porPagina + 1 : 0, hasta: Math.min(actual * porPagina, lista.length) }
}

export function PieTabla({ pag }) {
  return (
    <div className="table-footer">
      <span>Mostrando {pag.desde}–{pag.hasta} de {pag.total} registros</span>
      <Pagination page={pag.pagina} pages={pag.paginas} onChange={pag.setPagina} />
    </div>
  )
}

export function SinResultados() {
  return (
    <div className="table-empty">
      <Icon name="search" />
      <strong>Sin resultados</strong>
      <span>No hay registros que coincidan con la búsqueda.</span>
    </div>
  )
}

export function BotonAccion({ titulo, icono, onClick, peligro, deshabilitado }) {
  return (
    <button title={titulo} aria-label={titulo} className={peligro ? 'danger-action' : ''} onClick={onClick} disabled={deshabilitado}>
      <Icon name={icono} size={17} />
    </button>
  )
}

export function BarraHerramientas({ busqueda, setBusqueda, placeholder, children }) {
  return (
    <div className="list-toolbar">
      <div className="catalog-search">
        <Icon name="search" size={18} />
        <input value={busqueda} onChange={(e) => setBusqueda(e.target.value)} placeholder={placeholder} aria-label="Buscar" />
      </div>
      {children}
    </div>
  )
}

export function EncabezadoAdmin({ etiqueta, titulo, descripcion, accion, onAccion }) {
  return (
    <div className="admin-heading">
      <div>
        <span>{etiqueta}</span>
        <h1>{titulo}</h1>
        <p>{descripcion}</p>
      </div>
      {accion && <Button onClick={onAccion}>+ {accion}</Button>}
    </div>
  )
}

// Detalle de solo lectura (rótulo + valor)
export function Detalle({ filas }) {
  return (
    <div className="detalle-grid">
      {filas.map(([rotulo, valor]) => (
        <div className={['Descripción', 'Dirección', 'Dirección de envío', 'Motivo'].includes(rotulo) ? 'detalle-wide' : ''} key={rotulo}>
          <div className="detalle-item-icon"><Icon name={iconoDetalle(rotulo)} size={18} /></div>
          <div className="detalle-item-copy">
            <span>{rotulo}</span>
            {esEstadoDetalle(rotulo)
              ? <strong className={`detalle-badge ${tonoDetalle(rotulo, valor)}`}>{valor === '' || valor === null || valor === undefined ? '—' : valor}</strong>
              : <strong>{valor === '' || valor === null || valor === undefined ? '—' : valor}</strong>}
          </div>
        </div>
      ))}
    </div>
  )
}

function iconoDetalle(rotulo) {
  const texto = rotulo.toLowerCase()
  if (texto.includes('teléfono')) return 'phone'
  if (texto.includes('correo')) return 'mail'
  if (texto.includes('municipio') || texto.includes('departamento') || texto.includes('dirección')) return 'building'
  if (texto.includes('fecha')) return 'history'
  if (texto.includes('precio') || texto.includes('monto') || texto.includes('total')) return 'cart'
  if (texto.includes('stock') || texto.includes('existencia') || texto.includes('cantidad')) return 'box'
  if (texto.includes('categoría')) return 'tag'
  if (texto.includes('producto')) return 'box'
  if (texto.includes('descripción') || texto.includes('motivo')) return 'receipt'
  if (texto.includes('documento') || texto === 'id') return 'receipt'
  if (texto.includes('rol') || texto.includes('permiso')) return 'gear'
  if (texto.includes('estado')) return 'check'
  if (texto.includes('método')) return 'cart'
  return 'user'
}

function esEstadoDetalle(rotulo) {
  return rotulo === 'Estado' || rotulo === 'Nivel de stock'
}

function tonoDetalle(rotulo, valor) {
  const texto = String(valor || '').toLowerCase()
  if (texto.includes('inactivo') || texto.includes('cancel') || texto.includes('rechaz') || texto.includes('agotado')) return 'danger'
  if (texto.includes('pendiente') || texto.includes('bajo')) return 'warning'
  if (texto.includes('proceso')) return 'info'
  if (rotulo === 'Nivel de stock') return 'neutral'
  if (texto.includes('normal') || texto.includes('activo') || texto.includes('entregado') || texto.includes('finalizada')) return 'success'
  return 'neutral'
}
