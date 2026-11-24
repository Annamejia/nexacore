// =====================================================================
// Validaciones de formularios (equivalentes a los "validator" de un
// TextFormField en Flutter). Cada función devuelve '' si el valor es
// válido o un mensaje de error si no lo es.
// =====================================================================

export const PASSWORD_MIN = 10
export const PASSWORD_MAX = 20

// Caracteres especiales aceptados en la contraseña
const ESPECIALES = /[!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?~`¡¿]/

export const requerido = (valor, etiqueta = 'Este campo') =>
  String(valor ?? '').trim() === '' ? `${etiqueta} es obligatorio.` : ''

export const correoValido = (valor) => {
  if (!String(valor ?? '').trim()) return 'El correo es obligatorio.'
  return /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(valor.trim()) ? '' : 'Ingresa un correo válido (ej: nombre@correo.com).'
}

// Solo letras (con tildes y ñ) y espacios
export const nombreValido = (valor, etiqueta = 'El nombre', obligatorio = true) => {
  const v = String(valor ?? '').trim()
  if (!v) return obligatorio ? `${etiqueta} es obligatorio.` : ''
  if (v.length < 2) return `${etiqueta} debe tener al menos 2 letras.`
  return /^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ' ]+$/.test(v) ? '' : `${etiqueta} solo puede contener letras.`
}

export const documentoValido = (valor) => {
  const v = String(valor ?? '').trim()
  if (!v) return 'El número de documento es obligatorio.'
  return /^[0-9]{5,15}$/.test(v) ? '' : 'El documento debe tener solo números (5 a 15 dígitos).'
}

export const telefonoValido = (valor) => {
  const v = String(valor ?? '').trim()
  if (!v) return 'El teléfono es obligatorio.'
  return /^[0-9]{7,10}$/.test(v) ? '' : 'El teléfono debe tener entre 7 y 10 números.'
}

export const contrasenaValida = (valor) => {
  const v = String(valor ?? '')
  if (!v) return 'La contraseña es obligatoria.'
  if (/\s/.test(v)) return 'La contraseña no puede tener espacios.'
  if (v.length < PASSWORD_MIN) return `La contraseña debe tener mínimo ${PASSWORD_MIN} caracteres.`
  if (v.length > PASSWORD_MAX) return `La contraseña debe tener máximo ${PASSWORD_MAX} caracteres.`
  if (!ESPECIALES.test(v)) return 'La contraseña debe incluir al menos un carácter especial (ej: ! @ # $ %).'
  return ''
}

export const confirmacionValida = (contrasena, confirmacion) => {
  if (!confirmacion) return 'Confirma tu contraseña.'
  return contrasena === confirmacion ? '' : 'Las contraseñas no coinciden.'
}

export const enteroPositivo = (valor, etiqueta = 'El valor') => {
  const n = Number(valor)
  if (valor === '' || valor === null || valor === undefined) return `${etiqueta} es obligatorio.`
  if (!Number.isInteger(n) || n <= 0) return `${etiqueta} debe ser un número entero mayor que 0.`
  return ''
}

export const decimalPositivo = (valor, etiqueta = 'El valor') => {
  const n = Number(valor)
  if (valor === '' || valor === null || valor === undefined) return `${etiqueta} es obligatorio.`
  if (!Number.isFinite(n) || n <= 0) return `${etiqueta} debe ser un número mayor que 0.`
  return ''
}

// Quita los campos sin error para dejar solo los mensajes
export const soloErrores = (errores) =>
  Object.fromEntries(Object.entries(errores).filter(([, mensaje]) => mensaje))

// Validación completa del formulario de registro (Cliente o Usuario)
export function validarRegistro(f, { esCliente }) {
  return soloErrores({
    tipo_documento: requerido(f.tipo_documento, 'El tipo de documento'),
    documento: documentoValido(f.documento),
    primer_nombre: nombreValido(f.primer_nombre, 'El primer nombre'),
    segundo_nombre: nombreValido(f.segundo_nombre, 'El segundo nombre', false),
    primer_apellido: nombreValido(f.primer_apellido, 'El primer apellido'),
    segundo_apellido: nombreValido(f.segundo_apellido, 'El segundo apellido', false),
    correo: correoValido(f.correo),
    ...(esCliente
      ? {
          telefono: telefonoValido(f.telefono),
          departamento: requerido(f.departamento, 'El departamento'),
          municipio: requerido(f.municipio, 'El municipio'),
          direccion: requerido(f.direccion, 'La dirección'),
        }
      : {}),
    password: contrasenaValida(f.password),
    confirmar: confirmacionValida(f.password, f.confirmar),
  })
}
