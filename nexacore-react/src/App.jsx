// Componente raíz: sesión, permisos, navegación por hash (#pagina), carrito y tema.
import { useCallback, useEffect, useState } from 'react'
import { useDB } from './lib/useDB.js'
import { datosDeSesion, guardarSesion, leerSesion, puede } from './lib/auth.js'
import { obtenerEstado, recargar } from './lib/db.js'
import { Modal, Button, ProveedorAvisos, useAviso } from './components/ui'
import { Header, Footer, Home, Catalogo, DetalleProducto, Carrito, Checkout, Contacto } from './pages/store/tienda.jsx'
import { Acceso } from './pages/store/acceso.jsx'
import { Perfil } from './pages/store/perfil.jsx'
import { MarcoAdmin, ContextoAdmin, MENU } from './pages/admin/comunes.jsx'
import { Dashboard } from './pages/admin/dashboard.jsx'
import { Categorias } from './pages/admin/categorias.jsx'
import { Productos } from './pages/admin/productos.jsx'
import { Proveedores } from './pages/admin/proveedores.jsx'
import { Compras } from './pages/admin/compras.jsx'
import { Pedidos } from './pages/admin/pedidos.jsx'
import { Clientes, HistorialCliente } from './pages/admin/clientes.jsx'
import { Devoluciones } from './pages/admin/devoluciones.jsx'
import { Usuarios } from './pages/admin/usuarios.jsx'
import { Configuracion } from './pages/admin/configuracion.jsx'

const PAGINAS_TIENDA = ['home', 'catalog', 'detail', 'cart', 'checkout', 'access', 'login', 'profile', 'support']
const PAGINAS_ADMIN = [...MENU.map(([, pagina]) => pagina), 'admin-historial']
const PAGINAS = [...PAGINAS_TIENDA, ...PAGINAS_ADMIN]
// Permiso que exige cada página del panel
const PERMISO_PAGINA = { ...Object.fromEntries(MENU.map(([, pagina, , permiso]) => [pagina, [permiso, 'Consultar']])), 'admin-historial': ['Clientes', 'Consultar historial'] }

const paginaDelHash = () => {
  const h = window.location.hash.slice(1)
  return PAGINAS.includes(h) ? h : 'home'
}

function leerJSON(clave, defecto) {
  try { return JSON.parse(window.localStorage.getItem(clave) || 'null') ?? defecto } catch { return defecto }
}

function Aplicacion() {
  const s = useDB()
  const avisar = useAviso()
  const [rawPagina, setRawPagina] = useState(paginaDelHash)
  const [params, setParams] = useState({})
  const [productoId, setProductoId] = useState(null)
  const [carrito, setCarrito] = useState(() => leerJSON('nexacore-cart-v2', {}))
  const [dark, setDark] = useState(() => window.localStorage.getItem('nexacore-theme') === 'dark')
  const [consulta, setConsulta] = useState('')
  const [sesion, setSesion] = useState(leerSesion)
  const [perfilLogin, setPerfilLogin] = useState('cliente')
  const [avisoAcceso, setAvisoAcceso] = useState('')
  const [cerrarAbierto, setCerrarAbierto] = useState(false)

  const datos = datosDeSesion(s, sesion)
  const can = (permiso, privilegio = 'Consultar') => puede(s, datos, permiso, privilegio)

  // ¿Puede esta sesión ver la página pedida? (cada perfil solo entra a lo suyo)
  const permitida = (pagina) => {
    if (pagina.startsWith('admin')) {
      if (!datos || datos.rolNombre === 'Cliente') return false
      const [permiso, privilegio] = PERMISO_PAGINA[pagina] || []
      return Boolean(permiso) && can(permiso, privilegio)
    }
    if (pagina === 'profile' || pagina === 'checkout') return datos?.rolNombre === 'Cliente'
    return true
  }
  const pagina = permitida(rawPagina) ? rawPagina : rawPagina === 'checkout' || rawPagina === 'profile' ? 'login' : 'access'

  // Carga las tablas desde la API al abrir la app y cada vez que la pestaña vuelve a tener el foco
  useEffect(() => {
    recargar()
    const alEnfocar = () => recargar()
    window.addEventListener('focus', alEnfocar)
    return () => window.removeEventListener('focus', alEnfocar)
  }, [])
  // Si la cuenta de la sesión ya no existe, quedó inactiva o el token venció, se cierra la sesión
  useEffect(() => {
    if (sesion && s.cargado && !s.error && !datos) { guardarSesion(null); setSesion(null) }
  }, [sesion, datos, s.cargado, s.error])
  useEffect(() => {
    const alCambiar = () => setRawPagina(paginaDelHash())
    window.addEventListener('popstate', alCambiar)
    window.addEventListener('hashchange', alCambiar)
    return () => { window.removeEventListener('popstate', alCambiar); window.removeEventListener('hashchange', alCambiar) }
  }, [])
  useEffect(() => { try { window.localStorage.setItem('nexacore-cart-v2', JSON.stringify(carrito)) } catch { /* sin almacenamiento */ } }, [carrito])
  useEffect(() => { try { window.localStorage.setItem('nexacore-theme', dark ? 'dark' : 'light') } catch { /* sin almacenamiento */ } }, [dark])
  useEffect(() => { window.scrollTo(0, 0) }, [pagina])
  // Si pidió pagar sin iniciar sesión, el login le explica por qué
  useEffect(() => { if (pagina === 'login' && rawPagina === 'checkout') { setPerfilLogin('cliente'); setAvisoAcceso('Inicia sesión como cliente para continuar con tu compra.') } }, [pagina, rawPagina])

  const go = useCallback((destino, nuevos = {}) => {
    setParams(nuevos)
    setRawPagina(destino)
    window.history.pushState(null, '', `#${destino}`)
  }, [])
  const abrirProducto = (id) => { setProductoId(id); go('detail') }

  const agregar = (id, cantidad = 1) => {
    const p = s.producto.find((x) => x.id_producto === id)
    if (!p || p.existencia_actual === 0) return avisar('Este producto está agotado.', 'error')
    const nueva = Math.min((carrito[id] || 0) + cantidad, p.existencia_actual)
    setCarrito({ ...carrito, [id]: nueva })
    avisar(nueva < (carrito[id] || 0) + cantidad ? `Solo hay ${p.existencia_actual} unidades de ${p.nombre}.` : `${p.nombre} agregado al carrito`)
  }
  const cantidadCarrito = Object.values(carrito).reduce((a, b) => a + b, 0)

  const alIniciar = (nuevaSesion) => {
    guardarSesion(nuevaSesion)
    setSesion(nuevaSesion)
    setAvisoAcceso('')
    let destino
    if (nuevaSesion.perfil === 'cliente') {
      destino = rawPagina === 'checkout' ? 'checkout' : 'profile'
    } else {
      const estadoActual = obtenerEstado()
      const cuenta = datosDeSesion(estadoActual, nuevaSesion)
      destino = MENU.find(([, , , permiso]) => puede(estadoActual, cuenta, permiso, 'Consultar'))?.[1]
      if (!destino) {
        setPerfilLogin(nuevaSesion.perfil)
        setAvisoAcceso('Tu sesión fue validada, pero tu usuario no tiene permisos para consultar ningún módulo. Solicita al Administrador que revise tu rol.')
        go('access')
        return
      }
    }
    avisar('Sesión iniciada correctamente')
    go(destino, nuevaSesion.perfil === 'cliente' && destino === 'profile' ? { pestana: 'Mis pedidos' } : {})
  }
  const cerrarSesion = () => {
    const anterior = sesion?.perfil || 'cliente'
    guardarSesion(null)
    setSesion(null)
    setCerrarAbierto(false)
    setPerfilLogin(anterior)
    setAvisoAcceso('Sesión cerrada correctamente')
    go('login')
  }

  let contenido = null
  if (!s.cargado) {
    contenido = (
      <main className="container page empty-cart">
        <h1>{s.error ? 'No se pudo conectar con la API' : 'Cargando NexaCore…'}</h1>
        {s.error && <p>{s.error}</p>}
        {s.error && <Button onClick={() => recargar()}>Reintentar</Button>}
      </main>
    )
  } else if (pagina.startsWith('admin')) {
    const vista = {
      'admin-dashboard': <Dashboard go={go} />, 'admin-categorias': <Categorias />, 'admin-productos': <Productos />, 'admin-proveedores': <Proveedores />,
      'admin-compras': <Compras />, 'admin-pedidos': <Pedidos />, 'admin-clientes': <Clientes go={go} />, 'admin-devoluciones': <Devoluciones />,
      'admin-usuarios': <Usuarios />, 'admin-config': <Configuracion />, 'admin-historial': <HistorialCliente idCliente={params.cliente} go={go} />,
    }[pagina]
    contenido = (
      <ContextoAdmin.Provider value={{ s, datos, can }}>
        <MarcoAdmin pagina={pagina} go={go} datos={datos} can={can} onLogout={() => setCerrarAbierto(true)}>{vista}</MarcoAdmin>
      </ContextoAdmin.Provider>
    )
  } else if (pagina === 'access' || pagina === 'login') contenido = <Acceso go={go} perfil={perfilLogin} setPerfil={setPerfilLogin} alIniciar={alIniciar} aviso={avisoAcceso} />
  else {
    const tienda = {
      home: <Home s={s} go={go} add={agregar} abrirProducto={abrirProducto} />,
      catalog: <Catalogo s={s} query={consulta} setQuery={setConsulta} add={agregar} abrirProducto={abrirProducto} categoriaInicial={params.categoria} key={params.categoria || 'todas'} />,
      detail: <DetalleProducto s={s} idProducto={productoId} add={agregar} go={go} abrirProducto={abrirProducto} key={productoId} />,
      cart: <Carrito s={s} carrito={carrito} setCarrito={setCarrito} go={go} />,
      checkout: datos && <Checkout s={s} cliente={datos.cuenta} carrito={carrito} setCarrito={setCarrito} go={go} abrirPedido={(id) => go('profile', { pestana: 'Seguimiento de pedido', pedido: id })} />,
      profile: datos && <Perfil s={s} datos={datos} onLogout={() => setCerrarAbierto(true)} pestanaInicial={params.pestana} pedidoInicial={params.pedido} key={`${params.pestana}${params.pedido}`} />,
      support: <Contacto />,
    }[pagina]
    contenido = (
      <>
        <Header page={pagina} go={go} cartCount={cantidadCarrito} dark={dark} setDark={setDark} query={consulta} setQuery={setConsulta} datos={datos} onLogout={() => setCerrarAbierto(true)} />
        {tienda}
        <Footer go={go} />
      </>
    )
  }
  return (
    <div className={dark ? 'app dark' : 'app'}>
      {contenido}
      {cerrarAbierto && (
        <Modal title="¿Cerrar sesión?" onClose={() => setCerrarAbierto(false)} acciones={<><Button kind="ghost" onClick={() => setCerrarAbierto(false)}>Cancelar</Button><Button kind="danger" onClick={cerrarSesion}>Cerrar sesión</Button></>}>
          <p>Tu sesión actual finalizará y volverás a la pantalla de acceso.</p>
        </Modal>
      )}
    </div>
  )
}

export default function App() {
  return (
    <ProveedorAvisos>
      <Aplicacion />
    </ProveedorAvisos>
  )
}
