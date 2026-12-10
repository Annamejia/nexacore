// Categorías (simple) y Productos (compuesto: Producto + Categoria + Galeria_fotos).
import crypto from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import { Router } from 'express'
import multer from 'multer'
import { requireCan } from '../auth.js'
import { guardarArchivo } from '../comprobantes.js'
import { config } from '../config.js'
import { one, pool, query, tx } from '../db.js'
import * as svc from '../services.js'
import { PRODUCTO_SELECT, productoConFotos } from '../queries.js'
import { bad, conflict, need, notFound, num, text, wrap } from '../util.js'

export const router = Router()

/* ------------------------------- Categorías ------------------------------- */

// Cualquier usuario del panel puede listarlas (se usan en selects).
router.get(
  '/categorias',
  requireCan(['Categorías', 'Consultar'], ['Productos', 'Consultar'], ['Productos', 'Crear'], ['Productos', 'Editar']),
  wrap(async (_req, res) => {
    res.json(
      await query(
        `SELECT c.*, (SELECT COUNT(*)::int FROM producto p WHERE p.id_categoria = c.id_categoria) AS productos
         FROM categoria c
         ORDER BY c.nombre`
      )
    )
  })
)

router.post(
  '/categorias',
  requireCan(['Categorías', 'Crear']),
  wrap(async (req, res) => {
    need(req.body, [['nombre', 'nombre']])
    const r = await pool.query(
      'INSERT INTO categoria (nombre) VALUES ($1) RETURNING id_categoria',
      [text(req.body.nombre)]
    )
    res.status(201).json(await one('SELECT * FROM categoria WHERE id_categoria = $1', [r.rows[0].id_categoria]))
  })
)

router.put(
  '/categorias/:id',
  requireCan(['Categorías', 'Editar']),
  wrap(async (req, res) => {
    need(req.body, [['nombre', 'nombre']])
    const r = await pool.query(
      'UPDATE categoria SET nombre = $1 WHERE id_categoria = $2',
      [text(req.body.nombre), req.params.id]
    )
    if (!r.rowCount) throw notFound('La categoría no existe.')
    res.json(await one('SELECT * FROM categoria WHERE id_categoria = $1', [req.params.id]))
  })
)

router.delete(
  '/categorias/:id',
  requireCan(['Categorías', 'Eliminar']),
  wrap(async (req, res) => {
    const used = await one('SELECT COUNT(*)::int AS n FROM producto WHERE id_categoria = $1', [req.params.id])
    if (used.n) throw conflict('No se puede eliminar: hay productos en esta categoría.')
    const r = await pool.query('DELETE FROM categoria WHERE id_categoria = $1', [req.params.id])
    if (!r.rowCount) throw notFound('La categoría no existe.')
    res.status(204).end()
  })
)

/* ------------------------------- Productos ------------------------------- */

function datosProducto(b) {
  need(b, [['codigo_barra', 'código de barras'], ['nombre', 'nombre'], ['id_categoria', 'categoría']])
  const d = {
    id_categoria: num(b.id_categoria),
    codigo_barra: text(b.codigo_barra),
    nombre: text(b.nombre),
    descripcion: text(b.descripcion).slice(0, 255),
    stock_min: num(b.stock_min ?? 0),
    stock_max: num(b.stock_max ?? 0),
    precio_compra: num(b.precio_compra ?? 0),
    precio_venta: num(b.precio_venta),
    estado: text(b.estado) || 'Activo',
  }
  if (!Number.isInteger(d.id_categoria)) throw bad('Selecciona una categoría.')
  if (!Number.isInteger(d.stock_min) || d.stock_min < 0 || !Number.isInteger(d.stock_max) || d.stock_max < d.stock_min) {
    throw bad('El stock máximo debe ser mayor o igual al mínimo.')
  }
  if (!(d.precio_compra >= 0) || !(d.precio_venta > 0)) throw bad('Revisa los precios de compra y venta.')
  if (!['Activo', 'Inactivo'].includes(d.estado)) throw bad('Estado no válido.')
  return d
}

const verProductos = ['Productos', 'Consultar']

// GET /api/productos?q=&id_categoria=&estado=&alerta=   (también lo usan los formularios de compras y pedidos)
router.get(
  '/productos',
  requireCan(verProductos, ['Compras', 'Crear'], ['Compras', 'Editar'], ['Pedidos', 'Crear'], ['Pedidos', 'Editar']),
  wrap(async (req, res) => {
    const where = []
    const params = []
    if (req.query.q) {
      params.push(`%${req.query.q}%`, `%${req.query.q}%`)
      where.push(`(t.nombre ILIKE $${params.length - 1} OR t.codigo_barra ILIKE $${params.length})`)
    }
    if (req.query.id_categoria) {
      params.push(req.query.id_categoria)
      where.push(`t.id_categoria = $${params.length}`)
    }
    if (req.query.estado) {
      params.push(req.query.estado)
      where.push(`t.estado = $${params.length}`)
    }
    if (req.query.alerta) {
      params.push(req.query.alerta)
      where.push(`t.alerta_stock = $${params.length}`)
    }
    res.json(
      await query(
        `SELECT t.* FROM (${PRODUCTO_SELECT}) t ${where.length ? 'WHERE ' + where.join(' AND ') : ''} ORDER BY t.nombre`,
        params
      )
    )
  })
)

router.get(
  '/productos/:id',
  requireCan(verProductos, ['Compras', 'Crear'], ['Pedidos', 'Crear']),
  wrap(async (req, res) => {
    res.json(await productoConFotos(req.params.id))
  })
)

// existencia_actual no se edita: cambia con compras, pedidos, devoluciones y el inventario ciego.
// Al registrar se admite existencia_inicial (opcional, el aplicativo móvil la pide) y queda en el kárdex.
router.post(
  '/productos',
  requireCan(['Productos', 'Crear']),
  wrap(async (req, res) => {
    const d = datosProducto(req.body)
    const inicial = req.body.existencia_inicial === undefined || req.body.existencia_inicial === '' ? 0 : num(req.body.existencia_inicial)
    if (!Number.isInteger(inicial) || inicial < 0) throw bad('Las existencias iniciales deben ser un entero de cero en adelante.')
    const id = await tx(async (conn) => {
      const r = await conn.query(
        `INSERT INTO producto (
           id_categoria, codigo_barra, nombre, descripcion,
           stock_min, stock_max, existencia_actual, precio_compra, precio_venta, estado
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
         RETURNING id_producto`,
        [d.id_categoria, d.codigo_barra, d.nombre, d.descripcion, d.stock_min, d.stock_max, inicial, d.precio_compra, d.precio_venta, d.estado]
      )
      const nuevo = r.rows[0].id_producto
      if (inicial > 0) await svc.registrarMovimiento(conn, nuevo, 'Entrada', inicial, 'Registro inicial del producto')
      return nuevo
    })
    res.status(201).json(await productoConFotos(id))
  })
)

// Inventario ciego. Body: { items: [{ id_producto, contado }] } → ajusta y devuelve las diferencias aplicadas.
router.post(
  '/productos/inventario-ciego',
  requireCan(['Productos', 'Editar']),
  wrap(async (req, res) => {
    const ajustes = await tx((conn) => svc.ajustarInventario(conn, req.body?.items))
    res.json({ ajustes })
  })
)

// Kárdex del producto (entradas, salidas y ajustes), del más reciente al más antiguo.
router.get(
  '/productos/:id/movimientos',
  requireCan(verProductos),
  wrap(async (req, res) => {
    res.json(await query(
      `SELECT m.*, CONCAT_WS(' ', u.primer_nombre, u.primer_apellido) AS usuario
         FROM movimiento_inventario m LEFT JOIN usuario u ON u.id_usuario = m.id_usuario
        WHERE m.id_producto = $1 ORDER BY m.fecha DESC, m.id_movimiento DESC`,
      [num(req.params.id)]
    ))
  })
)

router.put(
  '/productos/:id',
  requireCan(['Productos', 'Editar']),
  wrap(async (req, res) => {
    const d = datosProducto(req.body)
    const r = await pool.query(
      `UPDATE producto
       SET id_categoria = $1, codigo_barra = $2, nombre = $3, descripcion = $4,
           stock_min = $5, stock_max = $6, precio_compra = $7, precio_venta = $8, estado = $9
       WHERE id_producto = $10`,
      [d.id_categoria, d.codigo_barra, d.nombre, d.descripcion, d.stock_min, d.stock_max, d.precio_compra, d.precio_venta, d.estado, req.params.id]
    )
    if (!r.rowCount) throw notFound('El producto no existe.')
    res.json(await productoConFotos(req.params.id))
  })
)

router.patch(
  '/productos/:id/estado',
  requireCan(['Productos', 'Cambiar estado']),
  wrap(async (req, res) => {
    if (!['Activo', 'Inactivo'].includes(req.body.estado)) throw bad('Estado no válido.')
    const r = await pool.query(
      'UPDATE producto SET estado = $1 WHERE id_producto = $2',
      [req.body.estado, req.params.id]
    )
    if (!r.rowCount) throw notFound('El producto no existe.')
    res.json(await productoConFotos(req.params.id))
  })
)

/* --------------------------- Galería de fotos --------------------------- */

fs.mkdirSync(config.uploadDir, { recursive: true })
const upload = multer({
  storage: multer.diskStorage({
    destination: config.uploadDir,
    filename: (_req, file, cb) => cb(null, `${crypto.randomUUID()}${path.extname(file.originalname).toLowerCase().replace(/[^.a-z0-9]/g, '')}`),
  }),
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  // El tipo que declara el navegador o el teléfono no siempre es fiable (a veces llega como
  // application/octet-stream): se acepta y luego se revisa el contenido real del archivo.
  fileFilter: (_req, file, cb) => (/^(image\/|application\/octet-stream$)/.test(file.mimetype) ? cb(null, true) : cb(bad(FORMATOS_FOTO))),
})
const FORMATOS_FOTO = 'Formato de imagen no permitido. Usa JPG, PNG, WEBP o GIF (máximo 5 MB).'

// Reconoce el formato por los primeros bytes del archivo.
function tipoImagen(b) {
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return ['image/jpeg', '.jpg']
  if (b.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return ['image/png', '.png']
  if (b.subarray(0, 4).toString('latin1') === 'RIFF' && b.subarray(8, 12).toString('latin1') === 'WEBP') return ['image/webp', '.webp']
  if (/^GIF8[79]a$/.test(b.subarray(0, 6).toString('latin1'))) return ['image/gif', '.gif']
  return null
}

// POST /api/productos/:id/fotos   (multipart: campo "foto", opcional "texto_alternativo")
router.post(
  '/productos/:id/fotos',
  requireCan(['Productos', 'Crear'], ['Productos', 'Editar']),
  upload.single('foto'),
  wrap(async (req, res) => {
    if (!req.file) throw bad('Adjunta una imagen en el campo "foto".')
    const contenido = await fs.promises.readFile(req.file.path)
    const tipo = tipoImagen(contenido)
    if (!tipo) {
      fs.unlink(req.file.path, () => {})
      throw bad(FORMATOS_FOTO)
    }
    const producto = await one('SELECT nombre FROM producto WHERE id_producto = $1', [req.params.id])
    if (!producto) {
      fs.unlink(req.file.path, () => {})
      throw notFound('El producto no existe.')
    }
    // El nombre guardado lleva la extensión del formato real (así el navegador muestra bien la foto).
    const nombre = `${path.basename(req.file.filename, path.extname(req.file.filename))}${tipo[1]}`
    if (nombre !== req.file.filename) await fs.promises.rename(req.file.path, path.join(config.uploadDir, nombre))
    await guardarArchivo(nombre, tipo[0], contenido, true)
    await pool.query(
      'INSERT INTO galeria_fotos (id_producto, url_imagen, texto_alternativo) VALUES ($1, $2, $3)',
      [req.params.id, `/uploads/${nombre}`, (text(req.body.texto_alternativo) || producto.nombre).slice(0, 150)]
    )
    res.status(201).json(await productoConFotos(req.params.id))
  })
)

router.delete(
  '/productos/:id/fotos/:id_foto',
  requireCan(['Productos', 'Editar']),
  wrap(async (req, res) => {
    const foto = await one(
      'SELECT * FROM galeria_fotos WHERE id_galeria_fotos = $1 AND id_producto = $2',
      [req.params.id_foto, req.params.id]
    )
    if (!foto) throw notFound('La foto no existe.')
    await pool.query('DELETE FROM galeria_fotos WHERE id_galeria_fotos = $1', [foto.id_galeria_fotos])
    if (foto.url_imagen.startsWith('/uploads/')) {
      fs.unlink(path.join(config.uploadDir, path.basename(foto.url_imagen)), () => {})
      await pool.query('DELETE FROM archivo WHERE nombre = $1', [path.basename(foto.url_imagen)])
    }
    res.status(204).end()
  })
)