// Configuración: Roles y permisos. Los módulos salen de la tabla permiso y las acciones de la tabla
// privilegio; lo que se marca se guarda en rol_permiso (id_rol, id_permiso, id_privilegio).
import { useState } from 'react'
import { Modal, Confirmar, Button, Entrada, AreaTexto, BarraHerramientas, EncabezadoAdmin, BotonAccion, SinResultados, Detalle, Icon, useAviso } from '../../components/ui'
import { guardarRol, guardarPermisosRol, permisosDelRol, PERMISOS, PRIVILEGIOS, PRIVILEGIOS_POR_PERMISO } from '../../lib/db.js'
import { requerido, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

export function Configuracion() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [modal, setModal] = useState(null)
  const filas = s.rol.filter((r) => r.nombre.toLowerCase().includes(busqueda.toLowerCase()))
  return (
    <>
      <EncabezadoAdmin etiqueta="CONFIGURACIÓN" titulo="Roles y permisos" descripcion="Define qué módulos y acciones puede usar cada rol." accion={can('Roles y permisos', 'Registrar') ? 'Nuevo rol' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar rol..." />
        <div className="table-wrap">
          <table>
            <thead><tr><th>Rol</th><th>Descripción</th><th>Usuarios</th><th>Permisos</th><th>Acciones</th></tr></thead>
            <tbody>
              {filas.map((r) => (
                <tr key={r.id_rol}>
                  <td><strong>{r.nombre}</strong></td><td>{r.descripcion}</td><td>{s.usuario.filter((u) => u.id_rol === r.id_rol).length}</td><td>{permisosDelRol(s, r.id_rol).size} asignados</td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', fila: r })} />
                    {can('Roles y permisos', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', fila: r })} />}
                    {can('Roles y permisos', 'Asignar permisos') && <BotonAccion titulo="Asignar permisos" icono="shield" onClick={() => setModal({ tipo: 'permisos', fila: r })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={5}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
      </section>
      {modal?.tipo === 'form' && <FormularioRol fila={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && (
        <Modal title="Detalle del rol" detalle icono="gear" descripcion="Información general del rol registrado en el sistema." onClose={() => setModal(null)} acciones={<Button kind="ghost" onClick={() => setModal(null)}>Cerrar</Button>}>
          <Detalle filas={[['Nombre', modal.fila.nombre], ['Descripción', modal.fila.descripcion], ['Permisos asignados', permisosDelRol(s, modal.fila.id_rol).size]]} />
        </Modal>
      )}
      {modal?.tipo === 'permisos' && <MatrizPermisos s={s} rol={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
    </>
  )
}

function FormularioRol({ fila, onClose, avisar }) {
  const [f, setF] = useState({ nombre: fila?.nombre || '', descripcion: fila?.descripcion || '' })
  const [errores, setErrores] = useState({})
  const guardar = async () => {
    const errs = soloErrores({ nombre: requerido(f.nombre, 'El nombre'), descripcion: requerido(f.descripcion, 'La descripción') })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarRol({ id_rol: fila?.id_rol, ...f })
    if (!r.ok) return setErrores({ nombre: r.mensaje })
    avisar(fila ? 'Rol actualizado' : 'Rol registrado. Ahora asígnale sus permisos.')
    onClose()
  }
  return (
    <Modal title={fila ? 'Editar rol' : 'Nuevo rol'} onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Entrada wide label="Nombre del rol" required value={f.nombre} onChange={(e) => { setF({ ...f, nombre: e.target.value }); setErrores({ ...errores, nombre: '' }) }} error={errores.nombre} autoFocus />
        <AreaTexto wide label="Descripción" required value={f.descripcion} onChange={(e) => { setF({ ...f, descripcion: e.target.value }); setErrores({ ...errores, descripcion: '' }) }} error={errores.descripcion} />
      </div>
    </Modal>
  )
}

// Matriz módulo x privilegio. Las celdas sin sentido (ej: "Registrar" en Dashboard) aparecen bloqueadas.
function MatrizPermisos({ s, rol, onClose, avisar }) {
  const bloqueado = rol.id_rol === 1
  const [marcados, setMarcados] = useState(() => new Set(s.rol_permiso.filter((rp) => rp.id_rol === rol.id_rol).map((rp) => `${rp.id_permiso}:${rp.id_privilegio}`)))
  const alternar = (clave) => { const n = new Set(marcados); n.has(clave) ? n.delete(clave) : n.add(clave); setMarcados(n) }
  const guardar = async () => {
    // Para poder usar un módulo hay que poder consultarlo
    const lista = [...marcados].filter((c) => { const [p] = c.split(':').map(Number); return marcados.has(`${p}:1`) })
    const r = await guardarPermisosRol(rol.id_rol, lista)
    if (!r.ok) return avisar(r.mensaje, 'error')
    avisar(`Permisos del rol ${rol.nombre} guardados`)
    onClose()
  }
  return (
    <Modal title={`Permisos del rol ${rol.nombre}`} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>{bloqueado ? 'Cerrar' : 'Cancelar'}</Button>{!bloqueado && <Button onClick={guardar}>Guardar permisos</Button>}</>}>
      {bloqueado && <div className="prototype-note">El rol Administrador siempre conserva todos los permisos.</div>}
      <p className="muted">Marca las acciones permitidas en cada módulo. Si un módulo no tiene «Consultar», no aparecerá en el menú del rol.</p>
      <div className="matriz-wrap">
        <table className="matriz">
          <thead><tr><th>Módulo</th>{PRIVILEGIOS.map((p) => <th key={p.id_privilegio} title={p.descripcion}>{p.nombre_privilegio}</th>)}</tr></thead>
          <tbody>
            {PERMISOS.map((m) => (
              <tr key={m.id_permiso}>
                <td><strong>{m.nombre_permiso}</strong></td>
                {PRIVILEGIOS.map((p) => {
                  const valido = PRIVILEGIOS_POR_PERMISO[m.id_permiso].includes(p.id_privilegio)
                  const clave = `${m.id_permiso}:${p.id_privilegio}`
                  return <td key={p.id_privilegio}>{valido ? <input type="checkbox" checked={marcados.has(clave)} disabled={bloqueado} onChange={() => alternar(clave)} aria-label={`${m.nombre_permiso}: ${p.nombre_privilegio}`} /> : <span className="no-aplica">—</span>}</td>
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </Modal>
  )
}
