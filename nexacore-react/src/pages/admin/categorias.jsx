// Categorías — formulario SIMPLE (nivel 1): una sola tabla y un solo CRUD.
// Tabla: categoria (id_categoria, nombre). La categoría no tiene estado: el estado vive en el producto.
import { useState } from 'react'
import { Modal, Confirmar, Button, Entrada, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, useAviso } from '../../components/ui'
import { guardarCategoria, eliminarCategoria } from '../../lib/db.js'
import { requerido, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

export function Categorias() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [modal, setModal] = useState(null) // { tipo: 'crear'|'editar'|'ver'|'eliminar', fila }
  const filas = s.categoria
    .map((c) => ({ ...c, productos: s.producto.filter((p) => p.id_categoria === c.id_categoria).length }))
    .filter((c) => c.nombre.toLowerCase().includes(busqueda.toLowerCase()))
    .sort((a, b) => a.nombre.localeCompare(b.nombre))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="CATÁLOGO" titulo="Categorías" descripcion="Clasifica los productos de la tienda." accion={can('Categorías', 'Registrar') ? 'Nueva categoría' : null} onAccion={() => setModal({ tipo: 'crear' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar categoría..." />
        <div className="table-wrap">
          <table>
            <thead><tr><th>ID</th><th>Nombre</th><th>Productos</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((c) => (
                <tr key={c.id_categoria}>
                  <td>{c.id_categoria}</td>
                  <td><strong>{c.nombre}</strong></td>
                  <td>{c.productos}</td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', fila: c })} />
                    {can('Categorías', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'editar', fila: c })} />}
                    {can('Categorías', 'Eliminar') && <BotonAccion titulo="Eliminar" icono="trash" peligro onClick={() => setModal({ tipo: 'eliminar', fila: c })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={4}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {(modal?.tipo === 'crear' || modal?.tipo === 'editar') && <FormularioCategoria fila={modal.fila} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && (
        <Modal title="Detalle de la categoría" detalle icono="tag" descripcion="Información general de la categoría registrada en el sistema." onClose={() => setModal(null)} acciones={<Button kind="ghost" onClick={() => setModal(null)}>Cerrar</Button>}>
          <Detalle filas={[['ID', modal.fila.id_categoria], ['Nombre', modal.fila.nombre], ['Productos asociados', modal.fila.productos]]} />
        </Modal>
      )}
      {modal?.tipo === 'eliminar' && (
        <Confirmar title="Eliminar categoría" peligro etiqueta="Eliminar" mensaje={`¿Eliminar la categoría «${modal.fila.nombre}»? Solo se puede eliminar si no tiene productos asociados.`} onClose={() => setModal(null)}
          onConfirm={async () => { const r = await eliminarCategoria(modal.fila.id_categoria); r.ok ? avisar('Categoría eliminada') : avisar(r.mensaje, 'error'); setModal(null) }} />
      )}
    </>
  )
}

function FormularioCategoria({ fila, onClose, avisar }) {
  const [nombre, setNombre] = useState(fila?.nombre || '')
  const [errores, setErrores] = useState({})
  const guardar = async () => {
    const errs = soloErrores({ nombre: requerido(nombre, 'El nombre') || (nombre.trim().length < 3 ? 'El nombre debe tener al menos 3 caracteres.' : nombre.length > 50 ? 'El nombre no puede superar 50 caracteres.' : '') })
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarCategoria({ id_categoria: fila?.id_categoria, nombre })
    if (!r.ok) return setErrores({ nombre: r.mensaje })
    avisar(fila ? 'Categoría actualizada' : 'Categoría registrada')
    onClose()
  }
  return (
    <Modal title={fila ? 'Editar categoría' : 'Nueva categoría'} onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Entrada wide label="Nombre" required value={nombre} onChange={(e) => { setNombre(e.target.value); setErrores({}) }} placeholder="Ej: Audio" error={errores.nombre} autoFocus />
      </div>
    </Modal>
  )
}
