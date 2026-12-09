// Usuarios — tabla usuario. El rol es una llave foránea (id_rol): se elige de una lista, no se escribe.
// La contraseña se pide al crear el usuario (se guarda cifrada) y no se muestra al editar.
import { useState } from 'react'
import { Modal, Confirmar, Button, Entrada, Seleccion, Contrasena, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, useAviso } from '../../components/ui'
import { guardarUsuario, cambiarEstadoUsuario, nombreCompleto, buscarPorId, TIPOS_DOCUMENTO } from '../../lib/db.js'
import { validarRegistro, requerido, correoValido, nombreValido, documentoValido, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

export function Usuarios() {
  const { s, can, datos } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [rol, setRol] = useState('')
  const [estado, setEstado] = useState('')
  const [modal, setModal] = useState(null)
  const rolDe = (u) => buscarPorId(s.rol, 'id_rol', u.id_rol)?.nombre || ''
  const filas = s.usuario
    .filter((u) => (`${nombreCompleto(u)} ${u.numero_documento} ${u.correo}`).toLowerCase().includes(busqueda.toLowerCase()) && (!rol || u.id_rol === Number(rol)) && (!estado || u.estado === estado))
    .sort((a, b) => nombreCompleto(a).localeCompare(nombreCompleto(b)))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="CONTROL DE ACCESO" titulo="Usuarios" descripcion="Personal interno del sistema. Las cuentas nuevas se activan aquí." accion={can('Usuarios', 'Registrar') ? 'Nuevo usuario' : null} onAccion={() => setModal({ tipo: 'form' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por nombre, documento o correo...">
          <select value={rol} onChange={(e) => setRol(e.target.value)} aria-label="Rol"><option value="">Todos los roles</option>{s.rol.map((r) => <option key={r.id_rol} value={r.id_rol}>{r.nombre}</option>)}</select>
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option><option>Activo</option><option>Inactivo</option></select>
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Usuario</th><th>Documento</th><th>Correo</th><th>Rol</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((u) => (
                <tr key={u.id_usuario}>
                  <td><strong>{nombreCompleto(u)}</strong></td><td>{u.tipo_documento} {u.numero_documento}</td><td>{u.correo}</td><td>{rolDe(u)}</td><td><StatusBadge label={u.estado} /></td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', fila: u })} />
                    {can('Usuarios', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'form', fila: u })} />}
                    {can('Usuarios', 'Cambiar estado') && u.id_usuario !== datos.cuenta.id_usuario && <BotonAccion titulo={u.estado === 'Activo' ? 'Inactivar' : 'Activar'} icono="refresh" peligro={u.estado === 'Activo'} onClick={() => setModal({ tipo: 'estado', fila: u })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={6}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {modal?.tipo === 'form' && <FormularioUsuario s={s} fila={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && (
        <Modal title="Detalle del usuario" detalle icono="user" descripcion="Información general del usuario registrado en el sistema." ancho="ancho" onClose={() => setModal(null)} acciones={<Button kind="ghost" onClick={() => setModal(null)}>Cerrar</Button>}>
          <Detalle filas={[['Tipo de documento', modal.fila.tipo_documento], ['Número de documento', modal.fila.numero_documento], ['Primer nombre', modal.fila.primer_nombre], ['Segundo nombre', modal.fila.segundo_nombre], ['Primer apellido', modal.fila.primer_apellido], ['Segundo apellido', modal.fila.segundo_apellido], ['Correo', modal.fila.correo], ['Rol', rolDe(modal.fila)], ['Estado', modal.fila.estado]]} />
        </Modal>
      )}
      {modal?.tipo === 'estado' && (
        <Confirmar title={modal.fila.estado === 'Activo' ? 'Inactivar usuario' : 'Activar usuario'} peligro={modal.fila.estado === 'Activo'} mensaje={`«${nombreCompleto(modal.fila)}» ${modal.fila.estado === 'Activo' ? 'ya no podrá iniciar sesión.' : 'podrá iniciar sesión con su correo y contraseña.'}`} onClose={() => setModal(null)}
          onConfirm={async () => { const r = await cambiarEstadoUsuario(modal.fila.id_usuario); r.ok ? avisar('Estado actualizado') : avisar(r.mensaje, 'error'); setModal(null) }} />
      )}
    </>
  )
}

function FormularioUsuario({ s, fila, onClose, avisar }) {
  const [f, setF] = useState({
    id_rol: fila ? String(fila.id_rol) : '', tipo_documento: fila?.tipo_documento || 'CC', numero_documento: fila?.numero_documento || '',
    primer_nombre: fila?.primer_nombre || '', segundo_nombre: fila?.segundo_nombre || '', primer_apellido: fila?.primer_apellido || '', segundo_apellido: fila?.segundo_apellido || '',
    correo: fila?.correo || '', password: '', confirmar: '',
  })
  const [errores, setErrores] = useState({})
  const cambiar = (c, v) => { setF({ ...f, [c]: v }); setErrores({ ...errores, [c]: '' }) }
  const guardar = async () => {
    const base = fila
      ? soloErrores({ documento: documentoValido(f.numero_documento), primer_nombre: nombreValido(f.primer_nombre, 'El primer nombre'), segundo_nombre: nombreValido(f.segundo_nombre, 'El segundo nombre', false), primer_apellido: nombreValido(f.primer_apellido, 'El primer apellido'), segundo_apellido: nombreValido(f.segundo_apellido, 'El segundo apellido', false), correo: correoValido(f.correo) })
      : validarRegistro({ ...f, documento: f.numero_documento }, { esCliente: false })
    const errs = { ...base, ...soloErrores({ id_rol: requerido(f.id_rol, 'El rol') }) }
    if (errs.documento) { errs.numero_documento = errs.documento; delete errs.documento }
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarUsuario({ id_usuario: fila?.id_usuario, ...f, estado: 'Activo' })
    if (!r.ok) return setErrores({ correo: r.mensaje })
    avisar(fila ? 'Usuario actualizado' : 'Usuario registrado')
    onClose()
  }
  return (
    <Modal title={fila ? 'Editar usuario' : 'Nuevo usuario'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Seleccion label="Tipo de documento" required value={f.tipo_documento} onChange={(e) => cambiar('tipo_documento', e.target.value)} opciones={TIPOS_DOCUMENTO.map((x) => ({ valor: x, texto: x }))} />
        <Entrada label="Número de documento" required value={f.numero_documento} onChange={(e) => cambiar('numero_documento', e.target.value)} inputMode="numeric" error={errores.numero_documento} />
        <Entrada label="Primer nombre" required value={f.primer_nombre} onChange={(e) => cambiar('primer_nombre', e.target.value)} error={errores.primer_nombre} />
        <Entrada label="Segundo nombre" value={f.segundo_nombre} onChange={(e) => cambiar('segundo_nombre', e.target.value)} error={errores.segundo_nombre} />
        <Entrada label="Primer apellido" required value={f.primer_apellido} onChange={(e) => cambiar('primer_apellido', e.target.value)} error={errores.primer_apellido} />
        <Entrada label="Segundo apellido" value={f.segundo_apellido} onChange={(e) => cambiar('segundo_apellido', e.target.value)} error={errores.segundo_apellido} />
        <Entrada label="Correo" required type="email" value={f.correo} onChange={(e) => cambiar('correo', e.target.value)} error={errores.correo} />
        <Seleccion label="Rol" required value={f.id_rol} onChange={(e) => cambiar('id_rol', e.target.value)} opciones={s.rol.map((r) => ({ valor: r.id_rol, texto: r.nombre }))} error={errores.id_rol} />
        {!fila && (<><Contrasena label="Contraseña" value={f.password} onChange={(e) => cambiar('password', e.target.value)} error={errores.password} /><Contrasena label="Confirmar contraseña" value={f.confirmar} onChange={(e) => cambiar('confirmar', e.target.value)} error={errores.confirmar} /></>)}
      </div>
    </Modal>
  )
}
