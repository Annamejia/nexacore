// Proveedores — todos los campos de la tabla proveedor, tanto en el listado como en el detalle y el formulario.
import { useState } from 'react'
import { Modal, Confirmar, Button, Entrada, Seleccion, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, useAviso } from '../../components/ui'
import { guardarProveedor, cambiarEstadoProveedor, MUNICIPIOS } from '../../lib/db.js'
import { requerido, correoValido, telefonoValido, documentoValido, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

const DOCUMENTOS = { Jurídica: ['NIT'], Natural: ['CC', 'CE', 'Pasaporte'] }

export function Proveedores() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [estado, setEstado] = useState('')
  const [modal, setModal] = useState(null)
  const filas = s.proveedor
    .filter((p) => (`${p.razon_social} ${p.numero_documento} ${p.correo}`).toLowerCase().includes(busqueda.toLowerCase()) && (!estado || p.estado === estado))
    .sort((a, b) => a.razon_social.localeCompare(b.razon_social))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="ABASTECIMIENTO" titulo="Proveedores" descripcion="Empresas y personas a quienes se les compra mercancía." accion={can('Proveedores', 'Registrar') ? 'Agregar proveedor' : null} onAccion={() => setModal({ tipo: 'crear' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por razón social, documento o correo...">
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option><option>Activo</option><option>Inactivo</option></select>
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Razón social</th><th>Tipo de persona</th><th>Documento</th><th>Teléfono</th><th>Correo</th><th>Municipio</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((p) => (
                <tr key={p.id_proveedor}>
                  <td><strong>{p.razon_social}</strong></td><td>{p.tipo_persona}</td><td>{p.tipo_documento} {p.numero_documento}</td><td>{p.telefono}</td><td>{p.correo}</td><td>{p.municipio}</td>
                  <td><StatusBadge label={p.estado} /></td>
                  <td className="table-actions">
                    <BotonAccion titulo="Consultar" icono="eye" onClick={() => setModal({ tipo: 'ver', fila: p })} />
                    {can('Proveedores', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'editar', fila: p })} />}
                    {can('Proveedores', 'Cambiar estado') && <BotonAccion titulo="Cambiar estado" icono="refresh" peligro onClick={() => setModal({ tipo: 'estado', fila: p })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={8}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {(modal?.tipo === 'crear' || modal?.tipo === 'editar') && <FormularioProveedor fila={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && (
        <Modal title="Detalle del proveedor" detalle icono="building" descripcion="Información general del proveedor registrado en el sistema." ancho="ancho" onClose={() => setModal(null)} acciones={<Button kind="ghost" onClick={() => setModal(null)}>Cerrar</Button>}>
          <Detalle filas={[['Razón social', modal.fila.razon_social], ['Tipo de persona', modal.fila.tipo_persona], ['Tipo de documento', modal.fila.tipo_documento], ['Número de documento', modal.fila.numero_documento], ['Teléfono', modal.fila.telefono], ['Correo', modal.fila.correo], ['Departamento', modal.fila.departamento], ['Municipio', modal.fila.municipio], ['Dirección', modal.fila.direccion], ['Estado', modal.fila.estado]]} />
        </Modal>
      )}
      {modal?.tipo === 'estado' && (
        <Confirmar title="Cambiar estado del proveedor" mensaje={`«${modal.fila.razon_social}» pasará a ${modal.fila.estado === 'Activo' ? 'Inactivo y no podrá usarse en nuevas compras' : 'Activo'}.`} onClose={() => setModal(null)}
          onConfirm={async () => { const r = await cambiarEstadoProveedor(modal.fila.id_proveedor); r.ok ? avisar('Estado actualizado') : avisar(r.mensaje, 'error'); setModal(null) }} />
      )}
    </>
  )
}

function FormularioProveedor({ fila, onClose, avisar }) {
  const [f, setF] = useState({
    tipo_persona: fila?.tipo_persona || 'Jurídica', tipo_documento: fila?.tipo_documento || 'NIT', numero_documento: fila?.numero_documento || '',
    razon_social: fila?.razon_social || '', telefono: fila?.telefono || '', correo: fila?.correo || '', departamento: fila?.departamento || 'Antioquia',
    municipio: fila?.municipio || '', direccion: fila?.direccion || '',
  })
  const [errores, setErrores] = useState({})
  const cambiar = (c, v) => {
    const extra = c === 'tipo_persona' ? { tipo_documento: DOCUMENTOS[v][0] } : {}
    setF({ ...f, [c]: v, ...extra })
    setErrores({ ...errores, [c]: '' })
  }
  const guardar = async () => {
    const errs = soloErrores({
      numero_documento: documentoValido(f.numero_documento), razon_social: requerido(f.razon_social, f.tipo_persona === 'Natural' ? 'El nombre' : 'La razón social'),
      telefono: telefonoValido(f.telefono), correo: correoValido(f.correo), departamento: requerido(f.departamento, 'El departamento'),
      municipio: requerido(f.municipio, 'El municipio'), direccion: requerido(f.direccion, 'La dirección'),
    })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarProveedor({ id_proveedor: fila?.id_proveedor, ...f })
    if (!r.ok) return setErrores({ numero_documento: r.mensaje })
    avisar(fila ? 'Proveedor actualizado' : 'Proveedor registrado')
    onClose()
  }
  return (
    <Modal title={fila ? 'Editar proveedor' : 'Agregar proveedor'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Seleccion label="Tipo de persona" required value={f.tipo_persona} onChange={(e) => cambiar('tipo_persona', e.target.value)} opciones={Object.keys(DOCUMENTOS).map((x) => ({ valor: x, texto: x }))} />
        <Seleccion label="Tipo de documento" required value={f.tipo_documento} onChange={(e) => cambiar('tipo_documento', e.target.value)} opciones={DOCUMENTOS[f.tipo_persona].map((x) => ({ valor: x, texto: x }))} />
        <Entrada label="Número de documento" required value={f.numero_documento} onChange={(e) => cambiar('numero_documento', e.target.value)} inputMode="numeric" error={errores.numero_documento} />
        <Entrada label={f.tipo_persona === 'Natural' ? 'Nombre completo' : 'Razón social'} required value={f.razon_social} onChange={(e) => cambiar('razon_social', e.target.value)} error={errores.razon_social} />
        <Entrada label="Teléfono" required value={f.telefono} onChange={(e) => cambiar('telefono', e.target.value)} inputMode="numeric" error={errores.telefono} />
        <Entrada label="Correo" required type="email" value={f.correo} onChange={(e) => cambiar('correo', e.target.value)} error={errores.correo} />
        <Entrada label="Departamento" required value={f.departamento} onChange={(e) => cambiar('departamento', e.target.value)} error={errores.departamento} />
        <Seleccion label="Municipio" required value={f.municipio} onChange={(e) => cambiar('municipio', e.target.value)} opciones={[...new Set([...MUNICIPIOS, f.municipio].filter(Boolean))].map((m) => ({ valor: m, texto: m }))} error={errores.municipio} />
        <Entrada wide label="Dirección" required value={f.direccion} onChange={(e) => cambiar('direccion', e.target.value)} error={errores.direccion} />
      </div>
    </Modal>
  )
}
