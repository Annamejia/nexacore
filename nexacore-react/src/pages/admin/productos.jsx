// Productos y fotografías — formulario COMPUESTO (nivel 2): producto + categoría (FK) + galeria_fotos.
// El stock (existencia_actual, stock_min, stock_max) vive en el producto: aquí NO hay módulo de inventario.
// La existencia solo cambia por compras (+), pedidos (-) y devoluciones (+); por eso no se edita a mano.
import { useState } from 'react'
import Image from '../../components/Image'
import { Modal, Confirmar, Button, Entrada, Seleccion, AreaTexto, Campo, BarraHerramientas, EncabezadoAdmin, BotonAccion, PieTabla, SinResultados, usePaginacion, Detalle, StatusBadge, Icon, money, useAviso } from '../../components/ui'
import { guardarProducto, cambiarEstadoProducto, eliminarFoto, categoriaDe, fotosProducto, nivelStock } from '../../lib/db.js'
import { requerido, enteroPositivo, decimalPositivo, soloErrores } from '../../lib/validators.js'
import { useAdmin } from './comunes.jsx'

const FORMATOS_FOTO = ['image/jpeg', 'image/png', 'image/webp', 'image/gif']

// Lee una imagen del equipo y la reduce (máx. 800 px) para no llenar el almacenamiento del navegador
function leerImagen(archivo) {
  return new Promise((resolver, rechazar) => {
    if (!FORMATOS_FOTO.includes(archivo.type) && !/\.(jpe?g|png|webp|gif)$/i.test(archivo.name)) {
      return rechazar(new Error(`«${archivo.name}» no es un formato permitido. Usa JPG, PNG, WEBP o GIF.`))
    }
    if (archivo.size > 5 * 1024 * 1024) return rechazar(new Error(`«${archivo.name}» supera los 5 MB.`))
    const lector = new FileReader()
    lector.onerror = () => rechazar(new Error('No se pudo leer el archivo.'))
    lector.onload = () => {
      const img = new window.Image()
      img.onerror = () => rechazar(new Error(`«${archivo.name}» no se pudo abrir.`))
      img.onload = () => {
        const escala = Math.min(1, 800 / Math.max(img.width, img.height))
        const lienzo = document.createElement('canvas')
        lienzo.width = Math.round(img.width * escala)
        lienzo.height = Math.round(img.height * escala)
        lienzo.getContext('2d').drawImage(img, 0, 0, lienzo.width, lienzo.height)
        resolver(lienzo.toDataURL('image/jpeg', 0.82))
      }
      img.src = lector.result
    }
    lector.readAsDataURL(archivo)
  })
}

export function Productos() {
  const { s, can } = useAdmin()
  const avisar = useAviso()
  const [busqueda, setBusqueda] = useState('')
  const [categoria, setCategoria] = useState('')
  const [estado, setEstado] = useState('')
  const [stock, setStock] = useState('')
  const [orden, setOrden] = useState('nombre')
  const [modal, setModal] = useState(null)
  const filas = s.producto
    .map((p) => ({ ...p, categoria: categoriaDe(s, p.id_categoria)?.nombre || '', nivel: nivelStock(p) }))
    .filter((p) => (`${p.nombre} ${p.codigo_barra}`).toLowerCase().includes(busqueda.toLowerCase()) && (!categoria || p.id_categoria === Number(categoria)) && (!estado || p.estado === estado) && (!stock || p.nivel === stock))
    .sort((a, b) => (orden === 'precio' ? b.precio_venta - a.precio_venta : orden === 'stock' ? a.existencia_actual - b.existencia_actual : a.nombre.localeCompare(b.nombre)))
  const pag = usePaginacion(filas)
  return (
    <>
      <EncabezadoAdmin etiqueta="CATÁLOGO" titulo="Productos" descripcion="Precios, existencias, estado y fotografías del catálogo." accion={can('Productos', 'Registrar') ? 'Agregar producto' : null} onAccion={() => setModal({ tipo: 'crear' })} />
      <section className="panel listing-panel">
        <BarraHerramientas busqueda={busqueda} setBusqueda={setBusqueda} placeholder="Buscar por nombre o código de barras...">
          <select value={categoria} onChange={(e) => setCategoria(e.target.value)} aria-label="Categoría"><option value="">Todas las categorías</option>{s.categoria.map((c) => <option key={c.id_categoria} value={c.id_categoria}>{c.nombre}</option>)}</select>
          <select value={estado} onChange={(e) => setEstado(e.target.value)} aria-label="Estado"><option value="">Todos los estados</option><option>Activo</option><option>Inactivo</option></select>
          <select value={stock} onChange={(e) => setStock(e.target.value)} aria-label="Nivel de stock"><option value="">Todo el stock</option><option>Normal</option><option>Stock bajo</option><option>Agotado</option></select>
          <select value={orden} onChange={(e) => setOrden(e.target.value)} aria-label="Ordenar"><option value="nombre">Nombre A–Z</option><option value="precio">Mayor precio</option><option value="stock">Menor existencia</option></select>
        </BarraHerramientas>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Código</th><th>Producto</th><th>Categoría</th><th>P. compra</th><th>P. venta</th><th>Existencia</th><th>Mín / Máx</th><th>Stock</th><th>Estado</th><th>Acciones</th></tr></thead>
            <tbody>
              {pag.visibles.map((p) => (
                <tr key={p.id_producto}>
                  <td>{p.codigo_barra}</td>
                  <td><strong>{p.nombre}</strong></td>
                  <td>{p.categoria}</td>
                  <td>{money(p.precio_compra)}</td>
                  <td>{money(p.precio_venta)}</td>
                  <td><strong>{p.existencia_actual}</strong></td>
                  <td>{p.stock_min} / {p.stock_max}</td>
                  <td><StatusBadge label={p.nivel} /></td>
                  <td><StatusBadge label={p.estado} /></td>
                  <td className="table-actions">
                    <BotonAccion titulo="Ver detalle" icono="eye" onClick={() => setModal({ tipo: 'ver', id: p.id_producto })} />
                    {can('Productos', 'Editar') && <BotonAccion titulo="Editar" icono="edit" onClick={() => setModal({ tipo: 'editar', id: p.id_producto })} />}
                    {can('Productos', 'Cambiar estado') && <BotonAccion titulo="Cambiar estado" icono="refresh" peligro onClick={() => setModal({ tipo: 'estado', id: p.id_producto })} />}
                  </td>
                </tr>
              ))}
              {!filas.length && <tr><td colSpan={10}><SinResultados /></td></tr>}
            </tbody>
          </table>
        </div>
        <PieTabla pag={pag} />
      </section>
      {(modal?.tipo === 'crear' || modal?.tipo === 'editar') && <FormularioProducto s={s} id={modal.id} onClose={() => setModal(null)} avisar={avisar} />}
      {modal?.tipo === 'ver' && <DetalleProducto s={s} id={modal.id} onClose={() => setModal(null)} />}
      {modal?.tipo === 'estado' && (() => { const p = s.producto.find((x) => x.id_producto === modal.id); return (
        <Confirmar title="Cambiar estado del producto" mensaje={`El producto «${p.nombre}» pasará a ${p.estado === 'Activo' ? 'Inactivo y dejará de mostrarse en la tienda' : 'Activo y volverá a mostrarse en la tienda'}.`} onClose={() => setModal(null)}
          onConfirm={async () => { const r = await cambiarEstadoProducto(modal.id); r.ok ? avisar('Estado actualizado') : avisar(r.mensaje, 'error'); setModal(null) }} />) })()}
    </>
  )
}

function DetalleProducto({ s, id, onClose }) {
  const p = s.producto.find((x) => x.id_producto === id)
  const fotos = fotosProducto(s, id)
  return (
    <Modal title="Detalle del producto" detalle icono="box" descripcion="Información general del producto registrado en el sistema." ancho="ancho" onClose={onClose} acciones={<Button kind="ghost" onClick={onClose}>Cerrar</Button>}>
      <Detalle filas={[
        ['Código de barras', p.codigo_barra], ['Nombre', p.nombre], ['Categoría', categoriaDe(s, p.id_categoria)?.nombre], ['Estado', p.estado],
        ['Precio de compra', money(p.precio_compra)], ['Precio de venta', money(p.precio_venta)], ['Existencia actual', p.existencia_actual], ['Nivel de stock', nivelStock(p)],
        ['Stock mínimo', p.stock_min], ['Stock máximo', p.stock_max], ['Descripción', p.descripcion],
      ]} />
      <h3 className="subtitulo">Fotografías ({fotos.length})</h3>
      <div className="galeria-admin">
        {fotos.map((f) => <figure key={f.id_galeria_fotos}><Image src={f.url_imagen} alt={f.texto_alternativo} width={120} height={100} /></figure>)}
      </div>
    </Modal>
  )
}

function FormularioProducto({ s, id, onClose, avisar }) {
  const original = id ? s.producto.find((p) => p.id_producto === id) : null
  const [f, setF] = useState({
    codigo_barra: original?.codigo_barra || '', nombre: original?.nombre || '', id_categoria: original ? String(original.id_categoria) : '',
    descripcion: original?.descripcion || '', stock_min: original ? String(original.stock_min) : '', stock_max: original ? String(original.stock_max) : '',
    precio_compra: original ? String(original.precio_compra) : '', precio_venta: original ? String(original.precio_venta) : '',
  })
  const [nuevas, setNuevas] = useState([]) // fotos por agregar (galeria_fotos)
  const [errores, setErrores] = useState({})
  const [fotoEliminar, setFotoEliminar] = useState(null)
  const existentes = id ? fotosProducto(s, id) : []
  const cambiar = (c, v) => { setF({ ...f, [c]: v }); setErrores({ ...errores, [c]: '' }) }

  const subir = async (e) => {
    const archivos = [...e.target.files]
    e.target.value = ''
    for (const a of archivos) {
      try {
        const url = await leerImagen(a)
        setNuevas((prev) => [...prev, { url_imagen: url, texto_alternativo: f.nombre || a.name }])
      } catch (error) {
        avisar(error.message, 'error')
      }
    }
    setErrores((prev) => ({ ...prev, fotos: '' }))
  }
  const guardar = async () => {
    const errs = soloErrores({
      codigo_barra: requerido(f.codigo_barra, 'El código de barras'), nombre: requerido(f.nombre, 'El nombre'), id_categoria: requerido(f.id_categoria, 'La categoría'),
      descripcion: requerido(f.descripcion, 'La descripción'), stock_min: enteroPositivo(f.stock_min, 'El stock mínimo'), stock_max: enteroPositivo(f.stock_max, 'El stock máximo'),
      precio_compra: decimalPositivo(f.precio_compra, 'El precio de compra'), precio_venta: decimalPositivo(f.precio_venta, 'El precio de venta'),
      fotos: existentes.length + nuevas.length === 0 ? 'Agrega al menos una fotografía del producto.' : '',
    })
    if (!errs.stock_min && !errs.stock_max && Number(f.stock_min) > Number(f.stock_max)) errs.stock_min = 'El mínimo no puede ser mayor al máximo.'
    if (!errs.precio_venta && !errs.precio_compra && Number(f.precio_venta) < Number(f.precio_compra)) errs.precio_venta = 'El precio de venta no puede ser menor al de compra.'
    setErrores(errs)
    if (Object.keys(errs).length) return
    const r = await guardarProducto({ id_producto: id, ...f }, nuevas)
    if (!r.ok) return setErrores({ codigo_barra: r.mensaje })
    avisar(id ? 'Producto actualizado' : 'Producto registrado')
    onClose()
  }
  return (
    <Modal title={id ? 'Editar producto' : 'Agregar producto'} ancho="ancho" onClose={onClose} acciones={<><Button kind="ghost" onClick={onClose}>Cancelar</Button><Button onClick={guardar}>Guardar</Button></>}>
      <div className="form-grid">
        <Entrada label="Código de barras" required value={f.codigo_barra} onChange={(e) => cambiar('codigo_barra', e.target.value)} error={errores.codigo_barra} />
        <Entrada label="Nombre" required value={f.nombre} onChange={(e) => cambiar('nombre', e.target.value)} error={errores.nombre} />
        <Seleccion label="Categoría" required value={f.id_categoria} onChange={(e) => cambiar('id_categoria', e.target.value)} opciones={s.categoria.map((c) => ({ valor: c.id_categoria, texto: c.nombre }))} error={errores.id_categoria} />
        <Entrada label="Existencia actual" value={original ? original.existencia_actual : 0} disabled readOnly ayuda="Se actualiza con las compras, los pedidos y las devoluciones." />
        <AreaTexto wide label="Descripción" required value={f.descripcion} onChange={(e) => cambiar('descripcion', e.target.value)} error={errores.descripcion} />
        <Entrada label="Stock mínimo" required type="number" min="1" value={f.stock_min} onChange={(e) => cambiar('stock_min', e.target.value)} error={errores.stock_min} />
        <Entrada label="Stock máximo" required type="number" min="1" value={f.stock_max} onChange={(e) => cambiar('stock_max', e.target.value)} error={errores.stock_max} />
        <Entrada label="Precio de compra" required type="number" min="0" value={f.precio_compra} onChange={(e) => cambiar('precio_compra', e.target.value)} error={errores.precio_compra} />
        <Entrada label="Precio de venta" required type="number" min="0" value={f.precio_venta} onChange={(e) => cambiar('precio_venta', e.target.value)} error={errores.precio_venta} />
        <Campo wide label="Fotografías (galería)" required error={errores.fotos} ayuda="Puedes subir varias imágenes (JPG, PNG, WEBP o GIF, máx. 5 MB cada una). La galería solo agrega y elimina fotos.">
          <label className="subir-fotos"><Icon name="upload" size={20} /> Subir fotografías<input type="file" accept=".jpg,.jpeg,.png,.webp,.gif,image/jpeg,image/png,image/webp,image/gif" multiple onChange={subir} /></label>
        </Campo>
      </div>
      {(existentes.length > 0 || nuevas.length > 0) && (
        <div className="galeria-admin">
          {existentes.map((fo) => (
            <figure key={fo.id_galeria_fotos}>
              <Image src={fo.url_imagen} alt={fo.texto_alternativo} width={120} height={100} />
              <button type="button" aria-label="Eliminar fotografía" onClick={() => setFotoEliminar(fo)}><Icon name="close" size={14} /></button>
            </figure>
          ))}
          {nuevas.map((fo, i) => (
            <figure key={i} className="nueva">
              <Image src={fo.url_imagen} alt={fo.texto_alternativo} width={120} height={100} />
              <button type="button" aria-label="Quitar fotografía" onClick={() => setNuevas(nuevas.filter((_, k) => k !== i))}><Icon name="close" size={14} /></button>
              <small>Nueva</small>
            </figure>
          ))}
        </div>
      )}
      {fotoEliminar && (
        <Confirmar title="Eliminar fotografía" peligro etiqueta="Eliminar" mensaje="Esta fotografía se quitará de la galería del producto." onClose={() => setFotoEliminar(null)}
          onConfirm={async () => { if (existentes.length + nuevas.length <= 1) avisar('El producto debe conservar al menos una fotografía.', 'error'); else { const r = await eliminarFoto(fotoEliminar.id_galeria_fotos); if (!r.ok) avisar(r.mensaje, 'error') } setFotoEliminar(null) }} />
      )}
    </Modal>
  )
}
