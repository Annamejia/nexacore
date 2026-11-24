// =====================================================================
// Autenticación contra la API (POST /api/auth/login).
// - Cliente -> tabla cliente (correo + password)
// - Administrador / Vendedor / otros roles -> tabla usuario (correo + password + id_rol)
// Las contraseñas se validan en el servidor con bcrypt. El token JWT y la sesión viven
// en sessionStorage (se pierden al cerrar la pestaña).
// =====================================================================
import { abrirSesion, cerrarSesionAPI, iniciarSesionAPI, permisosDelRol, nombreCompleto, buscarPorId } from './db.js'

const CLAVE_SESION = 'nexacore-sesion'
export const PERFILES = ['cliente', 'vendedor', 'administrador']

export function leerSesion() {
  try {
    const sesion = JSON.parse(window.sessionStorage.getItem(CLAVE_SESION) || 'null')
    return sesion && PERFILES.includes(sesion.perfil) ? sesion : null
  } catch {
    return null
  }
}
export function guardarSesion(sesion) {
  try {
    if (sesion) window.sessionStorage.setItem(CLAVE_SESION, JSON.stringify(sesion))
    else window.sessionStorage.removeItem(CLAVE_SESION)
  } catch {
    // sin almacenamiento: la sesión dura mientras no se recargue la página
  }
  if (!sesion) cerrarSesionAPI() // borra el token y vuelve a cargar solo lo público
}

// Devuelve { ok, sesion } o { ok:false, mensaje, noRegistrado? }
export async function iniciarSesion({ perfil, correo, password }) {
  let r
  try {
    r = await iniciarSesionAPI(correo, password)
  } catch (error) {
    const noRegistrado = /No has sido registrado/i.test(error.message)
    return { ok: false, noRegistrado, mensaje: noRegistrado ? 'No has sido registrado con ese correo. ¿Aún no tienes cuenta? Regístrate.' : error.message }
  }
  const { session, token } = r
  if (perfil === 'cliente' && session.kind !== 'cliente') return { ok: false, mensaje: 'Ese correo pertenece a un usuario interno. Elige el perfil Vendedor o Administrador.' }
  if (perfil !== 'cliente' && session.kind === 'cliente') return { ok: false, mensaje: 'Ese correo pertenece a un cliente. Elige el perfil Cliente.' }
  // Los roles Administrador y Vendedor entran por su perfil; un rol personalizado puede usar cualquiera de los dos.
  const rol = (session.rol || '').toLowerCase()
  if (perfil !== 'cliente' && PERFILES.includes(rol) && rol !== perfil) {
    return { ok: false, mensaje: `Tu cuenta tiene el rol ${session.rol}. Elige ese perfil para ingresar.` }
  }
  await abrirSesion(token)
  return { ok: true, sesion: { perfil, id: session.id } }
}

// Datos para mostrar (nombre, rol, iniciales). Devuelve null si la cuenta ya no existe o está inactiva.
export function datosDeSesion(s, sesion) {
  if (!sesion || !s.kind) return null
  if (sesion.perfil === 'cliente') {
    if (s.kind !== 'cliente') return null
    const c = buscarPorId(s.cliente, 'id_cliente', sesion.id)
    if (!c || c.estado !== 'Activo') return null
    return { cuenta: c, nombre: nombreCompleto(c), rolNombre: 'Cliente', iniciales: `${c.primer_nombre[0]}${c.primer_apellido[0]}`.toUpperCase() }
  }
  if (s.kind !== 'staff') return null
  const u = buscarPorId(s.usuario, 'id_usuario', sesion.id)
  if (!u || u.estado !== 'Activo') return null
  const rol = buscarPorId(s.rol, 'id_rol', u.id_rol)
  return { cuenta: u, nombre: nombreCompleto(u), rolNombre: rol?.nombre || '', id_rol: u.id_rol, iniciales: `${u.primer_nombre[0]}${u.primer_apellido[0]}`.toUpperCase() }
}

// ¿El rol de la sesión tiene este privilegio sobre este módulo? (Salen de rol_permiso)
export function puede(s, datos, permiso, privilegio = 'Consultar') {
  if (!datos?.id_rol) return false
  return permisosDelRol(s, datos.id_rol).has(`${permiso}|${privilegio}`)
}
