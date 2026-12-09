import crypto from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import multer from 'multer'
import { config } from './config.js'
import { one, pool } from './db.js'
import { bad, notFound } from './util.js'

// Copia de los archivos subidos en la base de datos (publico = se puede servir en /uploads).
export const guardarArchivo = (nombre, tipo, contenido, publico) =>
  pool.query(
    `INSERT INTO archivo (nombre, tipo, contenido, publico) VALUES ($1, $2, $3, $4)
     ON CONFLICT (nombre) DO UPDATE SET tipo = EXCLUDED.tipo, contenido = EXCLUDED.contenido, publico = EXCLUDED.publico`,
    [nombre, tipo, contenido, publico],
  )

export const leerArchivo = (nombre, { soloPublico = false } = {}) =>
  one(`SELECT tipo, contenido FROM archivo WHERE nombre = $1${soloPublico ? ' AND publico' : ''}`, [nombre])

const directorio = path.resolve(config.receiptUploadDir)
const extensiones = {
  'application/pdf': '.pdf',
  'image/jpeg': '.jpg',
  'image/png': '.png',
}
const tiposPorExtension = {
  '.pdf': 'application/pdf',
  '.jpg': 'image/jpeg',
  '.png': 'image/png',
}

fs.mkdirSync(directorio, { recursive: true })

export const cargarComprobante = multer({
  storage: multer.diskStorage({
    destination: directorio,
    filename: (_req, file, cb) => cb(null, `${crypto.randomUUID()}${extensiones[file.mimetype] || ''}`),
  }),
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  fileFilter: (_req, file, cb) => (
    extensiones[file.mimetype]
      ? cb(null, true)
      : cb(bad('Adjunta un comprobante en formato PDF, JPG o PNG.'))
  ),
}).single('comprobante')

function nombreSeguro(nombre) {
  return /^[\da-f-]{36}\.(pdf|jpg|png)$/i.test(nombre || '')
}

async function borrarArchivo(ruta) {
  try {
    await fs.promises.unlink(ruta)
  } catch (error) {
    if (error.code !== 'ENOENT') console.error('No se pudo eliminar un comprobante reemplazado.', error)
  }
}

async function contenidoValido(file) {
  const buffer = await fs.promises.readFile(file.path)
  if (file.mimetype === 'application/pdf') return buffer.subarray(0, 5).toString() === '%PDF-'
  if (file.mimetype === 'image/jpeg') return buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff
  return buffer.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
}

export async function guardarComprobantePedido(idPedido, idCliente, file) {
  if (!file) throw bad('Selecciona el comprobante que deseas adjuntar.')

  try {
    if (!(await contenidoValido(file))) throw bad('El archivo no coincide con su formato. Selecciona un PDF, JPG o PNG válido.')
    // idCliente = null: lo adjunta el personal (cualquier pedido); si no, solo el cliente dueño del pedido.
    const pedido = idCliente === null
      ? await one('SELECT id_estado_pedido, comprobante_pago FROM pedido WHERE id_pedido = $1', [idPedido])
      : await one(
        'SELECT id_estado_pedido, comprobante_pago FROM pedido WHERE id_pedido = $1 AND id_cliente = $2',
        [idPedido, idCliente],
      )
    if (!pedido) throw notFound('El pedido no existe.')
    if (pedido.id_estado_pedido === 4) throw bad('No puedes adjuntar un comprobante a un pedido cancelado.')

    await guardarArchivo(file.filename, file.mimetype, await fs.promises.readFile(file.path), false)
    await pool.query('UPDATE pedido SET comprobante_pago = $1 WHERE id_pedido = $2', [file.filename, idPedido])
    if (nombreSeguro(pedido.comprobante_pago)) {
      await borrarArchivo(path.join(directorio, pedido.comprobante_pago))
      await pool.query('DELETE FROM archivo WHERE nombre = $1', [pedido.comprobante_pago])
    }
    return file.filename
  } catch (error) {
    await borrarArchivo(file.path)
    throw error
  }
}

export async function leerComprobantePedido(idPedido, idCliente = null) {
  const parametros = [idPedido]
  const restriccionCliente = idCliente === null ? '' : ' AND id_cliente = $2'
  if (idCliente !== null) parametros.push(idCliente)
  const pedido = await one(
    `SELECT comprobante_pago FROM pedido WHERE id_pedido = $1${restriccionCliente}`,
    parametros,
  )
  if (!pedido) throw notFound('El pedido no existe.')
  if (!nombreSeguro(pedido.comprobante_pago)) throw notFound('Este pedido no tiene un comprobante disponible.')

  const extension = path.extname(pedido.comprobante_pago).toLowerCase()
  let contenido
  try {
    contenido = await fs.promises.readFile(path.join(directorio, pedido.comprobante_pago))
  } catch (error) {
    if (error.code !== 'ENOENT') throw error
    // En la nube el disco se borra al reiniciar: la copia queda en la tabla archivo.
    contenido = (await leerArchivo(pedido.comprobante_pago))?.contenido
    if (!contenido) throw notFound('El archivo del comprobante ya no está disponible.')
  }
  return { contenido, tipo: tiposPorExtension[extension], extension }
}

export function responderComprobante(res, comprobante, idPedido) {
  res.set({
    'Content-Type': comprobante.tipo,
    'Content-Disposition': `inline; filename="comprobante-${idPedido}${comprobante.extension}"`,
    'Cache-Control': 'private, no-store',
    'X-Content-Type-Options': 'nosniff',
  }).send(comprobante.contenido)
}
