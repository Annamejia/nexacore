import crypto from 'node:crypto'
import bcrypt from 'bcryptjs'
import { Router } from 'express'
import { enviarCodigoRecuperacion } from '../correo.js'
import { authenticate, permisosDe, signToken } from '../auth.js'
import { one, pool } from '../db.js'
import { bad, checkPassword, EMAIL_RE, NAME_RE, need, text, wrap, HttpError } from '../util.js'

export const router = Router()

const nombre = (p) => [p.primer_nombre, p.segundo_nombre, p.primer_apellido, p.segundo_apellido].filter(Boolean).join(' ')

async function sesionDe(kind, id) {
  if (kind === 'cliente') {
    const c = await one("SELECT * FROM cliente WHERE id_cliente = $1 AND estado = 'Activo'", [id])
    return c && { kind, id, name: c.primer_nombre, full_name: nombre(c), email: c.correo }
  }
  const u = await one(
    `SELECT u.*, r.nombre AS rol
     FROM usuario u
     JOIN rol r ON r.id_rol = u.id_rol
     WHERE u.id_usuario = $1 AND u.estado = 'Activo' AND r.estado = 'Activo'`,
    [id],
  )
  if (!u) return null
  const permisos = [...(await permisosDe(id))].map((k) => k.split('|'))
  return {
    kind, id, name: u.primer_nombre, full_name: nombre(u), email: u.correo, id_rol: u.id_rol, rol: u.rol, permisos,
    primer_nombre: u.primer_nombre, segundo_nombre: u.segundo_nombre, primer_apellido: u.primer_apellido,
    segundo_apellido: u.segundo_apellido, telefono: u.telefono,
  }
}

const respuesta = async (kind, id) => {
  const session = await sesionDe(kind, id)
  return { token: signToken({ kind, id }), session }
}

// Bloqueo temporal: 5 intentos fallidos seguidos bloquean el correo durante 15 minutos.
const MAX_FALLOS = 5
const MINUTOS_BLOQUEO = 15

async function revisarBloqueo(email) {
  const r = await one('SELECT bloqueado_hasta FROM intento_login WHERE correo = $1 AND bloqueado_hasta > NOW()', [email])
  if (r) {
    const minutos = Math.max(1, Math.ceil((new Date(r.bloqueado_hasta) - Date.now()) / 60000))
    throw new HttpError(429, `Acceso bloqueado temporalmente por intentos fallidos. Intenta de nuevo en ${minutos} min.`)
  }
}

async function falloLogin(email, mensaje) {
  const { rows } = await pool.query(
    `INSERT INTO intento_login (correo, fallos) VALUES ($1, 1)
     ON CONFLICT (correo) DO UPDATE
       SET fallos = CASE WHEN intento_login.bloqueado_hasta IS NOT NULL THEN 1 ELSE intento_login.fallos + 1 END,
           bloqueado_hasta = NULL
     RETURNING fallos`,
    [email],
  )
  if (rows[0].fallos >= MAX_FALLOS) {
    await pool.query(`UPDATE intento_login SET bloqueado_hasta = NOW() + INTERVAL '${MINUTOS_BLOQUEO} minutes' WHERE correo = $1`, [email])
    throw new HttpError(429, `${mensaje.replace(/\.$/, '')}. Demasiados intentos: acceso bloqueado por ${MINUTOS_BLOQUEO} minutos.`)
  }
  throw new HttpError(401, mensaje)
}

// POST /api/auth/login  { email, password }  → { token, session }
router.post('/login', wrap(async (req, res) => {
  const email = text(req.body.email).toLowerCase()
  const password = String(req.body.password ?? '')
  if (!email || !password) throw bad('Completa el correo y la contraseña.')
  if (!EMAIL_RE.test(email)) throw bad('Ingresa un correo electrónico válido.')
  await revisarBloqueo(email)
  const usuario = await one('SELECT * FROM usuario WHERE correo = $1', [email])
  const cliente = usuario ? null : await one('SELECT * FROM cliente WHERE correo = $1', [email])
  if (!usuario && !cliente) await falloLogin(email, 'No has sido registrado con ese correo. Crea tu cuenta para continuar.')
  const row = usuario ?? cliente
  if (!(await bcrypt.compare(password, row.password))) await falloLogin(email, 'Correo o contraseña incorrectos. Verifica tus datos.')
  await pool.query('DELETE FROM intento_login WHERE correo = $1', [email])
  if (row.estado !== 'Activo') throw new HttpError(403, 'Esta cuenta está inactiva. Solicita la activación a un Administrador.')
  const kind = usuario ? 'staff' : 'cliente'
  const id = usuario ? usuario.id_usuario : cliente.id_cliente
  const out = await respuesta(kind, id)
  if (!out.session) throw new HttpError(403, 'Tu rol está inactivo. Contacta a un Administrador.')
  res.json(out)
}))

// POST /api/auth/register  → crea un Cliente (cualquier persona puede registrarse) y abre sesión
router.post('/register', wrap(async (req, res) => {
  const b = req.body
  // Vendedor / Administrador: la cuenta nace Inactiva y un Administrador debe activarla en Usuarios.
  if (['vendedor', 'administrador'].includes(text(b.tipo).toLowerCase())) {
    need(b, [['primer_nombre', 'primer nombre'], ['primer_apellido', 'primer apellido'], ['documento', 'documento'], ['correo', 'correo']])
    for (const [k, label] of [['primer_nombre', 'primer nombre'], ['segundo_nombre', 'segundo nombre'], ['primer_apellido', 'primer apellido'], ['segundo_apellido', 'segundo apellido']]) {
      if (text(b[k]) && !NAME_RE.test(text(b[k]))) throw bad(`El ${label} solo puede tener letras.`)
    }
    const correo = text(b.correo).toLowerCase()
    if (!/^\d{6,15}$/.test(text(b.documento))) throw bad('El documento debe tener entre 6 y 15 dígitos, sin puntos.')
    if (!EMAIL_RE.test(correo)) throw bad('Ingresa un correo electrónico válido.')
    const msg = checkPassword(b.password)
    if (msg) throw bad(msg)
    if (b.password !== b.confirm_password) throw bad('Las contraseñas no coinciden.')
    if (await one('SELECT 1 FROM usuario WHERE correo = $1 UNION ALL SELECT 1 FROM cliente WHERE correo = $1', [correo])) {
      throw new HttpError(409, 'Ese correo ya está registrado. Inicia sesión.')
    }
    const rol = await one('SELECT id_rol FROM rol WHERE LOWER(nombre) = $1', [text(b.tipo).toLowerCase()])
    if (!rol) throw bad('El rol solicitado no existe.')
    await pool.query(
      `INSERT INTO usuario (id_rol, tipo_documento, numero_documento, primer_nombre, segundo_nombre,
                            primer_apellido, segundo_apellido, correo, password, estado)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'Inactivo')`,
      [rol.id_rol, text(b.tipo_documento) || 'CC', text(b.documento), text(b.primer_nombre), text(b.segundo_nombre),
        text(b.primer_apellido), text(b.segundo_apellido), correo, await bcrypt.hash(b.password, 10)],
    )
    return res.status(201).json({ pendiente: true })
  }
  need(b,[['primer_nombre', 'primer nombre'], ['primer_apellido', 'primer apellido'], ['documento', 'documento'], ['correo', 'correo'], ['telefono', 'teléfono'], ['departamento', 'departamento'], ['municipio', 'municipio'], ['direccion', 'dirección']])
  for (const [k, label] of [['primer_nombre', 'primer nombre'], ['segundo_nombre', 'segundo nombre'], ['primer_apellido', 'primer apellido'], ['segundo_apellido', 'segundo apellido']]) {
    if (text(b[k]) && !NAME_RE.test(text(b[k]))) throw bad(`El ${label} solo puede tener letras.`)
  }
  const correo = text(b.correo).toLowerCase()
  if (!/^\d{6,15}$/.test(text(b.documento))) throw bad('El documento debe tener entre 6 y 15 dígitos, sin puntos.')
  if (!EMAIL_RE.test(correo)) throw bad('Ingresa un correo electrónico válido.')
  if (!/^\d{7,12}$/.test(text(b.telefono).replace(/\s/g, ''))) throw bad('El teléfono debe tener entre 7 y 12 dígitos.')
  const msg = checkPassword(b.password)
  if (msg) throw bad(msg)
  if (b.password !== b.confirm_password) throw bad('Las contraseñas no coinciden.')
  if (await one('SELECT 1 FROM usuario WHERE correo = $1', [correo])) throw new HttpError(409, 'Ese correo ya está registrado.')
  const hash = await bcrypt.hash(b.password, 10)
  const r = await pool.query(
    `INSERT INTO cliente (
       tipo_documento, documento, primer_nombre, segundo_nombre,
       primer_apellido, segundo_apellido, correo, password,
       telefono, departamento, municipio, direccion, estado
     )
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, 'Activo')
     RETURNING id_cliente`,
    [
      text(b.tipo_documento) || 'CC',
      text(b.documento),
      text(b.primer_nombre),
      text(b.segundo_nombre),
      text(b.primer_apellido),
      text(b.segundo_apellido),
      correo,
      hash,
      text(b.telefono).replace(/\s/g, ''),
      text(b.departamento),
      text(b.municipio),
      text(b.direccion),
    ],
  )
  res.status(201).json(await respuesta('cliente', r.rows[0].id_cliente))
}))

// GET /api/auth/me → sesión vigente con sus permisos
router.get('/me', authenticate, wrap(async (req, res) => {
  const session = await sesionDe(req.auth.kind, req.auth.id)
  if (!session) throw new HttpError(401, 'La cuenta ya no está activa.')
  res.json({ session })
}))

/* ---------------- Recuperar contraseña (código de 6 dígitos al correo) ---------------- */

const VIGENCIA_MIN = 30
const cuentaPorCorreo = async (correo) =>
  (await one('SELECT id_usuario AS id, estado FROM usuario WHERE correo = $1', [correo]))
  ?? (await one('SELECT id_cliente AS id, estado FROM cliente WHERE correo = $1', [correo]))

function correoValido(valor) {
  const correo = text(valor).toLowerCase()
  if (!correo) throw bad('Ingresa tu usuario (correo electrónico).')
  if (!EMAIL_RE.test(correo)) throw bad('Ingresa un correo electrónico válido.')
  return correo
}

// POST /api/auth/recuperar { email } → envía el código al correo (si está registrado)
router.post('/recuperar', wrap(async (req, res) => {
  const correo = correoValido(req.body.email)
  if (!(await cuentaPorCorreo(correo))) throw new HttpError(404, 'Usuario no registrado.')
  const codigo = String(crypto.randomInt(0, 1000000)).padStart(6, '0')
  await pool.query(
    `INSERT INTO recuperacion_clave (correo, codigo_hash, expira, intentos)
     VALUES ($1, $2, NOW() + INTERVAL '${VIGENCIA_MIN} minutes', 0)
     ON CONFLICT (correo) DO UPDATE SET codigo_hash = EXCLUDED.codigo_hash, expira = EXCLUDED.expira, intentos = 0`,
    [correo, await bcrypt.hash(codigo, 10)],
  )
  const via = await enviarCodigoRecuperacion(correo, codigo)
  res.json({ enviado: true, via, vigencia_minutos: VIGENCIA_MIN })
}))

async function verificarCodigo(correo, codigo) {
  if (!/^\d{6}$/.test(text(codigo))) throw bad('Ingresa el código de 6 dígitos.')
  const r = await one('SELECT *, expira < NOW() AS vencido FROM recuperacion_clave WHERE correo = $1', [correo])
  if (!r) throw bad('Solicita un código de verificación.')
  if (r.vencido) throw new HttpError(410, 'El código expiró. Solicita uno nuevo.')
  if (r.intentos >= 5) throw new HttpError(429, 'Demasiados intentos con este código. Solicita uno nuevo.')
  if (!(await bcrypt.compare(text(codigo), r.codigo_hash))) {
    await pool.query('UPDATE recuperacion_clave SET intentos = intentos + 1 WHERE correo = $1', [correo])
    throw bad('El código es incorrecto.')
  }
}

// POST /api/auth/recuperar/validar { email, codigo }
router.post('/recuperar/validar', wrap(async (req, res) => {
  await verificarCodigo(correoValido(req.body.email), req.body.codigo)
  res.json({ valido: true })
}))

// POST /api/auth/recuperar/cambiar { email, codigo, password, confirm_password }
router.post('/recuperar/cambiar', wrap(async (req, res) => {
  const correo = correoValido(req.body.email)
  await verificarCodigo(correo, req.body.codigo)
  const msg = checkPassword(req.body.password)
  if (msg) throw bad(msg)
  if (req.body.password !== req.body.confirm_password) throw bad('Las contraseñas no coinciden.')
  const hash = await bcrypt.hash(req.body.password, 10)
  const u = await pool.query('UPDATE usuario SET password = $1 WHERE correo = $2', [hash, correo])
  if (!u.rowCount) await pool.query('UPDATE cliente SET password = $1 WHERE correo = $2', [hash, correo])
  await pool.query('DELETE FROM recuperacion_clave WHERE correo = $1', [correo])
  await pool.query('DELETE FROM intento_login WHERE correo = $1', [correo])
  res.json({ actualizado: true })
}))

/* ---------------- Perfil del personal (nombre, correo y teléfono) ---------------- */

// PUT /api/auth/perfil { primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, correo, telefono }
router.put('/perfil', authenticate, wrap(async (req, res) => {
  if (req.auth.kind !== 'staff') throw new HttpError(403, 'Los clientes actualizan sus datos en Mi cuenta.')
  const b = req.body
  need(b, [['primer_nombre', 'nombre'], ['primer_apellido', 'apellido'], ['correo', 'correo'], ['telefono', 'teléfono']])
  for (const [k, label] of [['primer_nombre', 'primer nombre'], ['segundo_nombre', 'segundo nombre'], ['primer_apellido', 'primer apellido'], ['segundo_apellido', 'segundo apellido']]) {
    if (text(b[k]) && !NAME_RE.test(text(b[k]))) throw bad(`El ${label} solo puede tener letras.`)
  }
  const correo = text(b.correo).toLowerCase()
  if (!EMAIL_RE.test(correo)) throw bad('Ingresa un correo electrónico válido.')
  const telefono = text(b.telefono).replace(/\s/g, '')
  if (!/^\d{7,12}$/.test(telefono)) throw bad('El teléfono debe tener entre 7 y 12 dígitos.')
  if (await one('SELECT 1 FROM usuario WHERE correo = $1 AND id_usuario <> $2 UNION ALL SELECT 1 FROM cliente WHERE correo = $1', [correo, req.auth.id])) {
    throw new HttpError(409, 'Ese correo ya pertenece a otro usuario registrado.')
  }
  await pool.query(
    `UPDATE usuario SET primer_nombre = $1, segundo_nombre = $2, primer_apellido = $3, segundo_apellido = $4,
            correo = $5, telefono = $6
      WHERE id_usuario = $7`,
    [text(b.primer_nombre), text(b.segundo_nombre) || null, text(b.primer_apellido), text(b.segundo_apellido) || null, correo, telefono, req.auth.id],
  )
  res.json({ session: await sesionDe('staff', req.auth.id) })
}))
