import { useEffect, useState } from 'react'
import { Icon, Brand, Button, Entrada, Seleccion, Contrasena, useAviso } from '../../components/ui'
import { iniciarSesion } from '../../lib/auth.js'
import { registrarCuenta, TIPOS_DOCUMENTO, MUNICIPIOS } from '../../lib/db.js'
import { validarRegistro, correoValido, soloErrores, PASSWORD_MIN, PASSWORD_MAX } from '../../lib/validators.js'

export const TEXTOS_PERFIL = {
  cliente: {
    etiqueta: 'Cliente',
    kicker: 'ACCESO DE CLIENTES',
    titulo: 'Tu tecnología, en un solo lugar.',
    descripcion: 'Guarda tus favoritos, consulta pedidos y disfruta una experiencia más rápida.',
  },
  vendedor: {
    etiqueta: 'Vendedor',
    kicker: 'ACCESO DE VENDEDORES',
    titulo: 'Gestiona tus ventas en un solo lugar.',
    descripcion: 'Registra pedidos y atiende clientes desde una experiencia clara y conectada.',
  },
  administrador: {
    etiqueta: 'Administrador',
    kicker: 'ACCESO ADMINISTRATIVO',
    titulo: 'Control y operación en un solo lugar.',
    descripcion: 'Gestiona productos, compras, usuarios y reportes de forma segura.',
  },
}

const formularioVacio = {
  tipo_documento: 'CC', documento: '', primer_nombre: '', segundo_nombre: '', primer_apellido: '', segundo_apellido: '',
  correo: '', telefono: '', departamento: 'Antioquia', municipio: '', direccion: '', password: '', confirmar: '',
}

export function Acceso({ go, perfil, setPerfil, alIniciar, aviso: avisoInicial }) {
  const avisar = useAviso()
  const [modo, setModo] = useState('login')
  const [f, setF] = useState(formularioVacio)
  const [errores, setErrores] = useState({})
  const [mensaje, setMensaje] = useState(avisoInicial ? { texto: avisoInicial, ok: true } : null)
  const [paso, setPaso] = useState(1)
  const [enviando, setEnviando] = useState(false)
  const t = TEXTOS_PERFIL[perfil]
  const esCliente = perfil === 'cliente'
  useEffect(() => {
    if (avisoInicial) setMensaje({ texto: avisoInicial, ok: true })
  }, [avisoInicial])

  const cambiar = (campo, valor) => {
    setF({ ...f, [campo]: valor })
    if (errores[campo]) setErrores({ ...errores, [campo]: '' })
  }
  const irA = (nuevo) => {
    setModo(nuevo)
    setErrores({})
    setMensaje(null)
    setPaso(1)
    setF({ ...formularioVacio, correo: f.correo })
  }

  const enviar = async (evento) => {
    evento.preventDefault()
    if (enviando) return
    setMensaje(null)
    setEnviando(true)
    try {
      await procesar()
    } finally {
      setEnviando(false)
    }
  }

  const procesar = async () => {
    if (modo === 'login') {
      const errs = soloErrores({
        correo: correoValido(f.correo),
        password: f.password ? '' : 'La contraseña es obligatoria.',
      })
      setErrores(errs)
      if (Object.keys(errs).length) return
      const r = await iniciarSesion({ perfil, correo: f.correo, password: f.password })
      if (!r.ok) return setMensaje({ texto: r.mensaje, ok: false, noRegistrado: r.noRegistrado })
      alIniciar(r.sesion)
      return
    }
    if (modo === 'registro') {
      const errs = validarRegistro(f, { esCliente })
      setErrores(errs)
      if (Object.keys(errs).length) return
      const r = await registrarCuenta(perfil, f)
      if (!r.ok) return setMensaje({ texto: r.mensaje, ok: false })
      if (r.dato.activo) {
        avisar('Cuenta creada correctamente. ¡Bienvenido/a!')
        alIniciar({ perfil, id: r.dato.id })
      } else {
        setModo('login')
        setMensaje({ texto: 'Tu cuenta fue registrada y está inactiva. Un Administrador debe activarla para que puedas ingresar.', ok: true })
        setF({ ...formularioVacio, correo: f.correo })
      }
      return
    }
    if (paso === 1) {
      const e = correoValido(f.correo)
      setErrores(e ? { correo: e } : {})
      if (e) return
      setPaso(2)
      return
    }
    irA('login')
  }

  const titulo = modo === 'login' ? 'Inicia sesión' : modo === 'registro' ? 'Crea tu cuenta' : 'Recupera tu contraseña'
  const documentos = TIPOS_DOCUMENTO.map((x) => ({ valor: x, texto: x }))
  return (
    <main className="auth-page">
      <section className="auth-visual">
        <Brand onClick={() => go('home')} />
        <div>
          <span>BIENVENIDO A NEXACORE</span>
          <h1>{t.titulo}</h1>
          <p>{t.descripcion}</p>
        </div>
        <small>Prototipo académico · SENA</small>
      </section>
      <section className="auth-form">
        <button className="back-link" onClick={() => go('home')}>← Volver a la tienda</button>
        <form onSubmit={enviar} noValidate>
          <div className="auth-heading">
            <span className="auth-kicker">{t.kicker}</span>
            <h1>{titulo}</h1>
            <p>{modo === 'recuperar' ? 'Escribe tu correo para cambiar tu contraseña.' : modo === 'registro' ? 'Completa los datos. Los campos con * son obligatorios.' : 'Ingresa tus datos para continuar.'}</p>
          </div>
          {mensaje && (
            <div className={mensaje.ok ? 'form-message success' : 'form-message'} role="alert">
              {mensaje.texto}
              {mensaje.noRegistrado && <button type="button" className="inline-link" onClick={() => irA('registro')}>Crear mi cuenta</button>}
            </div>
          )}

          {modo === 'login' && (
            <div className="profile-selector" role="group" aria-label="Selecciona tu perfil">
              <span>Ingresar como</span>
              <div>
                {Object.entries(TEXTOS_PERFIL).map(([clave, x]) => (
                  <button type="button" key={clave} className={perfil === clave ? 'active' : ''} aria-pressed={perfil === clave} onClick={() => { setPerfil(clave); setErrores({}); setMensaje(null) }}>{x.etiqueta}</button>
                ))}
              </div>
            </div>
          )}

          {modo === 'registro' && (
            <div className="form-grid">
              <Seleccion label="Tipo de documento" required value={f.tipo_documento} onChange={(e) => cambiar('tipo_documento', e.target.value)} opciones={documentos} error={errores.tipo_documento} />
              <Entrada label="Número de documento" required value={f.documento} onChange={(e) => cambiar('documento', e.target.value)} placeholder="1017123456" inputMode="numeric" error={errores.documento} />
              <Entrada label="Primer nombre" required value={f.primer_nombre} onChange={(e) => cambiar('primer_nombre', e.target.value)} placeholder="Laura" error={errores.primer_nombre} />
              <Entrada label="Segundo nombre" value={f.segundo_nombre} onChange={(e) => cambiar('segundo_nombre', e.target.value)} placeholder="Opcional" error={errores.segundo_nombre} />
              <Entrada label="Primer apellido" required value={f.primer_apellido} onChange={(e) => cambiar('primer_apellido', e.target.value)} placeholder="Gómez" error={errores.primer_apellido} />
              <Entrada label="Segundo apellido" value={f.segundo_apellido} onChange={(e) => cambiar('segundo_apellido', e.target.value)} placeholder="Opcional" error={errores.segundo_apellido} />
              {esCliente && (
                <>
                  <Entrada label="Teléfono" required value={f.telefono} onChange={(e) => cambiar('telefono', e.target.value)} placeholder="3001234567" inputMode="numeric" error={errores.telefono} />
                  <Entrada label="Departamento" required value={f.departamento} onChange={(e) => cambiar('departamento', e.target.value)} placeholder="Antioquia" error={errores.departamento} />
                  <Seleccion label="Municipio" required value={f.municipio} onChange={(e) => cambiar('municipio', e.target.value)} opciones={MUNICIPIOS.map((m) => ({ valor: m, texto: m }))} error={errores.municipio} />
                  <Entrada label="Dirección" required value={f.direccion} onChange={(e) => cambiar('direccion', e.target.value)} placeholder="Carrera 43A # 10-35" error={errores.direccion} />
                </>
              )}
              {!esCliente && <Entrada wide label="Rol asignado" value={TEXTOS_PERFIL[perfil].etiqueta} disabled readOnly ayuda="Un Administrador debe activar tu cuenta antes de ingresar." />}
            </div>
          )}

          {(modo !== 'recuperar' || paso <= 2) && (
            <Entrada label="Correo electrónico" required type="email" value={f.correo} onChange={(e) => cambiar('correo', e.target.value)} placeholder="nombre@correo.com" error={errores.correo} autoComplete="email" disabled={modo === 'recuperar' && paso === 2} />
          )}
          {(modo === 'login' || modo === 'registro' || (modo === 'recuperar' && paso === 3)) && (
            <Contrasena label={modo === 'recuperar' ? 'Nueva contraseña' : 'Contraseña'} value={f.password} onChange={(e) => cambiar('password', e.target.value)} placeholder={modo === 'login' ? 'Tu contraseña' : `${PASSWORD_MIN} a ${PASSWORD_MAX} caracteres`} error={errores.password} autoComplete={modo === 'login' ? 'current-password' : 'new-password'} />
          )}
          {(modo === 'registro' || (modo === 'recuperar' && paso === 3)) && (
            <>
              <Contrasena label="Confirmar contraseña" value={f.confirmar} onChange={(e) => cambiar('confirmar', e.target.value)} placeholder="Repite la contraseña" error={errores.confirmar} autoComplete="new-password" />
              <small className="password-rules">La contraseña debe tener de {PASSWORD_MIN} a {PASSWORD_MAX} caracteres, sin espacios y con al menos un carácter especial (! @ # $ %).</small>
            </>
          )}
          {modo === 'recuperar' && paso === 2 && (
            <div className="recovery-card">
              <Icon name="lock" size={24} />
              <strong>Solicita el cambio a un Administrador</strong>
              <span>Por seguridad, la tienda aún no envía correos de recuperación. Un Administrador puede asignarte una nueva contraseña desde el panel.</span>
            </div>
          )}
          {modo === 'recuperar' && paso === 4 && (
            <div className="recovery-card">
              <Icon name="check" size={24} />
              <strong>Contraseña actualizada</strong>
              <span>Ya puedes iniciar sesión con tu nueva contraseña.</span>
            </div>
          )}
          {modo === 'login' && <button type="button" className="forgot" onClick={() => irA('recuperar')}>¿Olvidaste tu contraseña?</button>}

          <Button type="submit" className="full-button" disabled={enviando}>
            {enviando ? 'Procesando…' : modo === 'login' ? 'Iniciar sesión' : modo === 'registro' ? 'Registrarme' : paso === 1 ? 'Continuar' : 'Volver a iniciar sesión'}
          </Button>
          <div className="auth-switch">
            {modo === 'registro' ? '¿Ya tienes una cuenta?' : '¿Aún no tienes cuenta?'}
            <button type="button" onClick={() => irA(modo === 'registro' ? 'login' : 'registro')}>{modo === 'registro' ? 'Inicia sesión' : 'Regístrate'}</button>
          </div>
        </form>
      </section>
    </main>
  )
}
