// Pantallas públicas de la tienda: inicio, catálogo, detalle, carrito, pago y contacto.
// Los productos, categorías y existencias salen de las tablas producto, categoria y galeria_fotos.
import { useMemo, useState } from 'react'
import Image from '../../components/Image'
import { Icon, Brand, Button, StatusBadge, Pagination, SectionTitle, FormBlock, money, useAviso } from '../../components/ui'
import { categoriaDe, fotosProducto, imagenPrincipal, nivelStock, totales, guardarPedido, subirComprobantePedido, codigoPedido, nombreCompleto, METODOS_PAGO_LINEA, IVA_POR_DEFECTO } from '../../lib/db.js'

// Productos activos con los campos que usa la tienda + unidades vendidas (para "más populares")
export function catalogo(s) {
  const vendidas = new Map()
  for (const d of s.detalle_pedido) {
    const pedido = s.pedido.find((p) => p.id_pedido === d.id_pedido)
    if (pedido && [2, 3].includes(pedido.id_estado_pedido)) vendidas.set(d.id_producto, (vendidas.get(d.id_producto) || 0) + d.cantidad)
  }
  return s.producto
    .filter((p) => p.estado === 'Activo')
    .map((p) => ({ ...p, categoria: categoriaDe(s, p.id_categoria)?.nombre || '', imagen: imagenPrincipal(s, p.id_producto), vendidas: vendidas.get(p.id_producto) || 0 }))
}

// ---------- Encabezado y pie ----------
export function Header({ page, go, cartCount, dark, setDark, query, setQuery, datos, onLogout }) {
  const [menuAbierto, setMenuAbierto] = useState(false)
  const [cuentaAbierta, setCuentaAbierta] = useState(false)
  const esCliente = datos?.rolNombre === 'Cliente'
  return (
    <>
      {page !== 'support' && (
        <div className="announcement">
          <span>Compra en línea con PSE, Nequi o tarjeta</span>
          <span className="announcement-extra">Pagos seguros</span>
        </div>
      )}
      <header className={page === 'support' ? 'header support-header' : 'header'}>
        <div className="header-main">
          <Brand onClick={() => go('home')} />
          <nav className={menuAbierto ? 'nav nav-open' : 'nav'}>
            <button className={page === 'home' ? 'active' : ''} onClick={() => go('home')}>Inicio</button>
            <button className={page === 'catalog' ? 'active' : ''} onClick={() => go('catalog')}>Catálogo</button>
            <button className={page === 'support' ? 'active' : ''} onClick={() => go('support')}>Contacto</button>
          </nav>
          <div className="header-actions">
            <div className="header-search">
              <Icon name="search" size={18} />
              <input aria-label="Buscar productos" value={query} onChange={(e) => setQuery(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && go('catalog')} placeholder="Buscar productos..." />
            </div>
            <button className="icon-button" onClick={() => setDark(!dark)} aria-label="Cambiar tema">
              <Icon name={dark ? 'sun' : 'moon'} />
            </button>
            <button className="icon-button desktop-icon" onClick={() => (datos ? setCuentaAbierta(!cuentaAbierta) : go('access'))} aria-label="Cuenta">
              <Icon name="user" />
            </button>
            <button className="login-text-button" onClick={() => (datos ? go(esCliente ? 'profile' : 'admin-dashboard') : go('access'))}>
              {datos ? (esCliente ? 'Mi cuenta' : 'Ir al panel') : 'Iniciar sesión'}
            </button>
            {datos && cuentaAbierta && (
              <div className="account-menu">
                <button onClick={() => { go(esCliente ? 'profile' : 'admin-dashboard'); setCuentaAbierta(false) }}>{esCliente ? 'Mi cuenta' : 'Ir al panel'}</button>
                <button className="danger-link" onClick={onLogout}>Cerrar sesión</button>
              </div>
            )}
            <button className="icon-button cart-button" onClick={() => go('cart')} aria-label="Carrito">
              <Icon name="cart" />
              {cartCount > 0 && <span>{cartCount}</span>}
            </button>
            <button className="icon-button menu-button" onClick={() => setMenuAbierto(!menuAbierto)} aria-label="Menú">
              <Icon name={menuAbierto ? 'close' : 'menu'} />
            </button>
          </div>
        </div>
      </header>
    </>
  )
}

export function Footer({ go }) {
  return (
    <footer className="footer">
      <div className="container footer-grid">
        <div>
          <Brand onClick={() => go('home')} />
          <p>Accesorios tecnológicos seleccionados para conectar tu día con lo que sigue.</p>
        </div>
        <div>
          <strong>Compra</strong>
          <button onClick={() => go('catalog')}>Catálogo</button>
          <button onClick={() => go('cart')}>Carrito</button>
        </div>
        <div>
          <strong>Ayuda</strong>
          <button onClick={() => go('support')}>Contacto</button>
          <button onClick={() => go('profile')}>Devoluciones (Mi cuenta)</button>
        </div>
        <div>
          <strong>NexaCore</strong>
          <button onClick={() => go('access')}>Ingresar al sistema</button>
        </div>
      </div>
      <div className="container footer-bottom">
        <span>© 2026 NexaCore. Prototipo académico.</span>
        <span>Medellín, Colombia</span>
      </div>
    </footer>
  )
}

// ---------- Tarjeta de producto ----------
export function ProductCard({ producto, onDetail, onAdd }) {
  const nivel = nivelStock(producto)
  return (
    <article className="product-card">
      <div className="product-image" onClick={onDetail}>
        <Image src={producto.imagen} alt={producto.nombre} width={560} height={420} />
      </div>
      <div className="product-info">
        <span className="product-category">{producto.categoria}</span>
        <h3 onClick={onDetail}>{producto.nombre}</h3>
        <div className="price-row">
          <strong>{money(producto.precio_venta)}</strong>
        </div>
        <div className="product-meta">
          <StatusBadge label={nivel} />
          <span>{producto.existencia_actual ? `${producto.existencia_actual} uds.` : 'Sin unidades'}</span>
        </div>
        <Button kind="secondary" onClick={onAdd} disabled={producto.existencia_actual === 0}>
          <Icon name="cart" size={17} /> Agregar al carrito
        </Button>
      </div>
    </article>
  )
}

// ---------- Inicio ----------
export function Home({ s, go, add, abrirProducto }) {
  const productos = useMemo(() => catalogo(s), [s])
  const destacados = [...productos].sort((a, b) => b.vendidas - a.vendidas).slice(0, 4)
  const portada = productos.find((p) => p.nombre.toLowerCase().includes('nexacore pro')) || destacados[0] || productos[0]
  const categorias = s.categoria
    .map((c) => ({ ...c, representante: productos.find((p) => p.id_categoria === c.id_categoria), cantidad: productos.filter((p) => p.id_categoria === c.id_categoria).length }))
    .filter((c) => c.representante)
  return (
    <main>
      <section className="hero container">
        <div className="hero-content">
          <div className="eyebrow">TECNOLOGÍA SIN LÍMITES</div>
          <h1>Conecta con el <span>siguiente nivel.</span></h1>
          <p>Accesorios diseñados para hacer más simple, potente y conectado cada momento de tu día.</p>
          <div className="hero-actions">
            <Button onClick={() => go('catalog')}>Explorar catálogo <Icon name="arrow" size={18} /></Button>
            {portada && <button className="text-link" onClick={() => abrirProducto(portada.id_producto)}>Ver producto destacado</button>}
          </div>
          <div className="hero-proof">
            <span><strong>{productos.length}</strong> productos</span>
            <span><strong>{categorias.length}</strong> categorías</span>
            <span><strong>{s.cliente.length}</strong> clientes</span>
          </div>
        </div>
        {portada && (
          <div className="hero-visual">
            <div className="hero-orbit orbit-one" />
            <div className="hero-orbit orbit-two" />
            <div className="hero-glow" />
            <Image src={portada.imagen} alt={portada.nombre} width={720} height={560} priority />
            <div className="floating-card floating-top">
              <span>NexaCore Pro</span>
              <strong>{money(portada.precio_venta)}</strong>
            </div>
            <div className="floating-card floating-bottom">
              <i />
              <span>Disponibles<strong>{portada.existencia_actual} unidades</strong></span>
            </div>
          </div>
        )}
      </section>

      <section className="container section">
        <SectionTitle eyebrow="ENCUENTRA TU ESENCIAL" title="Explora el universo NexaCore" action="Ver todas" onAction={() => go('catalog')} />
        <div className="category-grid">
          {categorias.slice(0, 4).map((c) => (
            <button className="category-card" key={c.id_categoria} onClick={() => go('catalog', { categoria: c.nombre })}>
              <Image src={c.representante.imagen} alt="" width={360} height={220} />
              <div>
                <span>{c.cantidad} {c.cantidad === 1 ? 'producto' : 'productos'}</span>
                <strong>{c.nombre}</strong>
              </div>
              <i><Icon name="arrow" size={18} /></i>
            </button>
          ))}
        </div>
      </section>

      <section className="container section">
        <SectionTitle eyebrow="LO MÁS VENDIDO" title="Productos destacados" action="Ver catálogo" onAction={() => go('catalog')} />
        <div className="product-grid">
          {destacados.map((p) => (
            <ProductCard key={p.id_producto} producto={p} onDetail={() => abrirProducto(p.id_producto)} onAdd={() => add(p.id_producto)} />
          ))}
        </div>
      </section>

      <section className="container section">
        <div className="benefits">
          {[
            ['shield', 'Compra protegida', 'Pagos y datos seguros'],
            ['truck', 'Seguimiento', 'Consulta el estado de tu pedido'],
            ['refresh', 'Devoluciones', 'Solicítalas desde Mi cuenta'],
            ['headset', 'Contacto', 'Te ayudamos con tu compra'],
          ].map(([icono, titulo, texto]) => (
            <div key={titulo}>
              <i><Icon name={icono} /></i>
              <span><strong>{titulo}</strong>{texto}</span>
            </div>
          ))}
        </div>
      </section>
    </main>
  )
}

// ---------- Catálogo ----------
export function Catalogo({ s, query, setQuery, add, abrirProducto, categoriaInicial }) {
  const productos = useMemo(() => catalogo(s), [s])
  const maximo = Math.max(100000, ...productos.map((p) => p.precio_venta))
  const [categoria, setCategoria] = useState(categoriaInicial || 'Todos')
  const [orden, setOrden] = useState('popular')
  const [soloDisponibles, setSoloDisponibles] = useState(false)
  const [precioMax, setPrecioMax] = useState(maximo)
  const [pagina, setPagina] = useState(1)
  const filtrados = useMemo(() => {
    const lista = productos.filter((p) =>
      (categoria === 'Todos' || p.categoria === categoria) && p.nombre.toLowerCase().includes(query.toLowerCase()) && p.precio_venta <= precioMax && (!soloDisponibles || p.existencia_actual > 0))
    return lista.sort((a, b) => (orden === 'low' ? a.precio_venta - b.precio_venta : orden === 'high' ? b.precio_venta - a.precio_venta : b.vendidas - a.vendidas))
  }, [productos, categoria, query, precioMax, soloDisponibles, orden])
  const paginas = Math.max(1, Math.ceil(filtrados.length / 6))
  const actual = Math.min(pagina, paginas)
  return (
    <main className="container page">
      <div className="page-heading">
        <span>CATÁLOGO NEXACORE</span>
        <h1>Explora nuestro catálogo</h1>
        <p>Tecnología útil, seleccionada para mejorar tu día a día.</p>
      </div>
      <div className="catalog-toolbar">
        <div className="catalog-search">
          <Icon name="search" />
          <input value={query} onChange={(e) => { setQuery(e.target.value); setPagina(1) }} placeholder="¿Qué estás buscando?" />
        </div>
        <select value={orden} onChange={(e) => setOrden(e.target.value)} aria-label="Ordenar productos">
          <option value="popular">Más vendidos</option>
          <option value="low">Menor precio</option>
          <option value="high">Mayor precio</option>
        </select>
      </div>
      <div className="catalog-layout">
        <aside className="filters">
          <div>
            <h3>Categoría</h3>
            {['Todos', ...s.categoria.map((c) => c.nombre)].map((item) => (
              <label key={item}>
                <input type="radio" name="categoria" checked={categoria === item} onChange={() => { setCategoria(item); setPagina(1) }} />
                {item}
                <span>{item === 'Todos' ? productos.length : productos.filter((p) => p.categoria === item).length}</span>
              </label>
            ))}
          </div>
          <div>
            <h3>Precio máximo</h3>
            <input type="range" min="10000" max={maximo} step="1000" value={precioMax} onChange={(e) => { setPrecioMax(Number(e.target.value)); setPagina(1) }} />
            <div className="range-labels"><span>$10.000</span><span>{money(precioMax)}</span></div>
          </div>
          <label className="check-filter">
            <input type="checkbox" checked={soloDisponibles} onChange={(e) => { setSoloDisponibles(e.target.checked); setPagina(1) }} /> Solo productos disponibles
          </label>
        </aside>
        <section className="catalog-results">
          <div className="results-count">
            <span>{filtrados.length} productos encontrados</span>
            {query && <button onClick={() => setQuery('')}>Limpiar búsqueda <Icon name="close" size={15} /></button>}
          </div>
          {filtrados.length ? (
            <div className="product-grid catalog-grid">
              {filtrados.slice((actual - 1) * 6, actual * 6).map((p) => (
                <ProductCard key={p.id_producto} producto={p} onDetail={() => abrirProducto(p.id_producto)} onAdd={() => add(p.id_producto)} />
              ))}
            </div>
          ) : (
            <div className="empty-state">
              <Icon name="search" size={34} />
              <h3>No encontramos coincidencias</h3>
              <p>Prueba con otro nombre o elimina los filtros.</p>
              <Button kind="secondary" onClick={() => { setQuery(''); setCategoria('Todos'); setSoloDisponibles(false); setPrecioMax(maximo) }}>Ver todos los productos</Button>
            </div>
          )}
          <Pagination page={actual} pages={paginas} onChange={setPagina} />
        </section>
      </div>
    </main>
  )
}

// ---------- Detalle del producto (galería desde la tabla galeria_fotos) ----------
export function DetalleProducto({ s, idProducto, add, go, abrirProducto }) {
  const productos = useMemo(() => catalogo(s), [s])
  const producto = productos.find((p) => p.id_producto === idProducto) || productos[0]
  const [cantidad, setCantidad] = useState(1)
  const [foto, setFoto] = useState(0)
  if (!producto) return null
  const fotos = fotosProducto(s, producto.id_producto)
  const principal = fotos[foto] || fotos[0]
  const relacionados = [...productos.filter((p) => p.id_categoria === producto.id_categoria && p.id_producto !== producto.id_producto), ...productos.filter((p) => p.id_categoria !== producto.id_categoria)].slice(0, 4)
  const agotado = producto.existencia_actual === 0
  return (
    <main className="container page detail-page">
      <button className="back-link" onClick={() => go('catalog')}>← Volver al catálogo</button>
      <div className="detail-grid">
        <section className="gallery">
          <div className="gallery-main">
            <Image src={principal?.url_imagen || producto.imagen} alt={principal?.texto_alternativo || producto.nombre} width={680} height={560} />
          </div>
          {fotos.length > 1 && (
            <div className="gallery-thumbs">
              {fotos.map((f, i) => (
                <button className={i === foto ? 'active' : ''} key={f.id_galeria_fotos} onClick={() => setFoto(i)}>
                  <Image src={f.url_imagen} alt={f.texto_alternativo} width={90} height={80} />
                </button>
              ))}
            </div>
          )}
        </section>
        <section className="detail-copy">
          <span className="product-category">{producto.categoria}</span>
          <h1>{producto.nombre}</h1>
          <div className="detail-price"><strong>{money(producto.precio_venta)}</strong> <small>+ IVA {IVA_POR_DEFECTO} %</small></div>
          <p>{producto.descripcion}</p>
          <StatusBadge label={nivelStock(producto)} />
          <div className="spec-list">
            <h3>Información del producto</h3>
            {producto.codigo_barra && <div><Icon name="box" size={17} /> Código de barras: {producto.codigo_barra}</div>}
            <div><Icon name="check" size={17} /> Unidades disponibles: {producto.existencia_actual}</div>
          </div>
          <div className="buy-row">
            <div className="quantity">
              <button onClick={() => setCantidad(Math.max(1, cantidad - 1))} aria-label="Menos">−</button>
              <span>{cantidad}</span>
              <button onClick={() => setCantidad(Math.min(producto.existencia_actual, cantidad + 1))} aria-label="Más">+</button>
            </div>
            <Button disabled={agotado} onClick={() => add(producto.id_producto, cantidad)}><Icon name="cart" size={18} /> Agregar al carrito</Button>
          </div>
          <Button kind="secondary" className="full-button" disabled={agotado} onClick={() => { add(producto.id_producto, cantidad); go('checkout') }}>Comprar ahora</Button>
          <div className="assurance-row">
            <span><Icon name="shield" /> Compra segura</span>
            <span><Icon name="refresh" /> Devoluciones desde Mi cuenta</span>
          </div>
        </section>
      </div>
      <section className="section">
        <SectionTitle title="También te puede interesar" />
        <div className="product-grid">
          {relacionados.map((p) => (
            <ProductCard key={p.id_producto} producto={p} onDetail={() => abrirProducto(p.id_producto)} onAdd={() => add(p.id_producto)} />
          ))}
        </div>
      </section>
    </main>
  )
}

// ---------- Carrito ----------
export function lineasDelCarrito(s, carrito) {
  return Object.entries(carrito)
    .map(([id, cantidad]) => ({ producto: catalogo(s).find((p) => p.id_producto === Number(id)), cantidad }))
    .filter((l) => l.producto)
    .map((l) => ({ ...l, id_producto: l.producto.id_producto, precio_unitario: l.producto.precio_venta, iva_producto: IVA_POR_DEFECTO }))
}

export function Carrito({ s, carrito, setCarrito, go }) {
  const lineas = lineasDelCarrito(s, carrito)
  const t = totales(lineas)
  const cambiar = (id, valor) => {
    const siguiente = { ...carrito }
    if (valor <= 0) delete siguiente[id]
    else siguiente[id] = valor
    setCarrito(siguiente)
  }
  if (!lineas.length)
    return (
      <main className="container page empty-cart">
        <div className="empty-icon"><Icon name="cart" size={42} /></div>
        <h1>Tu carrito está esperando por ti</h1>
        <p>Explora productos increíbles y encuentra ese accesorio que hace la diferencia.</p>
        <Button onClick={() => go('catalog')}>Explorar catálogo</Button>
      </main>
    )
  return (
    <main className="container page">
      <div className="page-heading compact"><span>TU SELECCIÓN</span><h1>Carrito de compras</h1></div>
      <div className="cart-layout">
        <section className="cart-list">
          {lineas.map(({ producto: p, cantidad }) => (
            <article className="cart-item" key={p.id_producto}>
              <Image src={p.imagen} alt={p.nombre} width={110} height={95} />
              <div className="cart-item-copy">
                <span>{p.categoria}</span>
                <h3>{p.nombre}</h3>
                <StatusBadge label={nivelStock(p)} />
              </div>
              <div className="quantity">
                <button onClick={() => cambiar(p.id_producto, cantidad - 1)} aria-label="Menos">−</button>
                <span>{cantidad}</span>
                <button onClick={() => cambiar(p.id_producto, Math.min(p.existencia_actual, cantidad + 1))} aria-label="Más">+</button>
              </div>
              <strong>{money(p.precio_venta * cantidad)}</strong>
              <button className="remove-button" onClick={() => cambiar(p.id_producto, 0)} aria-label="Eliminar producto del carrito"><Icon name="trash" /></button>
            </article>
          ))}
          <Button kind="ghost" onClick={() => go('catalog')}>← Continuar comprando</Button>
        </section>
        <aside className="order-summary">
          <h2>Resumen de compra</h2>
          <div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div>
          <div><span>IVA ({IVA_POR_DEFECTO} %)</span><strong>{money(t.iva)}</strong></div>
          <div className="summary-total"><span>Total</span><strong>{money(t.total)}</strong></div>
          <Button onClick={() => go('checkout')}>Proceder al pago <Icon name="arrow" /></Button>
          <small>Transacción protegida. Este prototipo no procesa pagos reales.</small>
        </aside>
      </div>
    </main>
  )
}

// ---------- Proceso de compra: crea un Pedido y su Detalle_Pedido ----------
export function Checkout({ s, cliente, carrito, setCarrito, go, abrirPedido }) {
  const aviso = useAviso()
  const lineas = lineasDelCarrito(s, carrito)
  const t = totales(lineas)
  const [paso, setPaso] = useState(1)
  const [pago, setPago] = useState('PSE')
  const [direccion, setDireccion] = useState(`${cliente.direccion}, ${cliente.municipio}`)
  const [errorDireccion, setErrorDireccion] = useState('')
  const [pedido, setPedido] = useState(null)
  const [archivoComprobante, setArchivoComprobante] = useState(null)
  const [comprobanteSubido, setComprobanteSubido] = useState(false)
  const [subiendoComprobante, setSubiendoComprobante] = useState(false)
  const [errorComprobante, setErrorComprobante] = useState('')
  const enviarComprobante = async () => {
    if (!archivoComprobante) return
    setSubiendoComprobante(true)
    try {
      const r = await subirComprobantePedido(pedido.id, archivoComprobante)
      if (!r.ok) return setErrorComprobante(r.mensaje)
      setArchivoComprobante(null)
      setComprobanteSubido(true)
      aviso('Comprobante enviado al administrador.')
    } finally {
      setSubiendoComprobante(false)
    }
  }

  if (pedido)
    return (
      <main className="container page confirmation">
        <div className="success-icon"><Icon name="check" size={34} /></div>
        <span>PEDIDO REGISTRADO</span>
        <h1>¡Gracias por tu compra!</h1>
        <p>Tu pedido <strong>{codigoPedido(pedido.id)}</strong> fue registrado correctamente.</p>
        <div className="confirmation-status"><StatusBadge label="Pendiente" /><span>Recibimos tu pedido y está en validación.</span></div>
        <div className="confirmation-card"><span>Método de pago</span><strong>{pedido.pago} · {money(pedido.total)}</strong><small>Flujo visual: no se realiza ningún cobro real.</small></div>
        <section className="receipt-upload">
          <div className="receipt-upload-heading">
            <Icon name="receipt" size={22} />
            <div><strong>Adjunta tu comprobante de pago</strong><p>Si ya realizaste el pago fuera de NexaCore, sube aquí el comprobante para que el equipo pueda revisarlo. PDF, JPG o PNG (máx. 5 MB).</p></div>
          </div>
          {comprobanteSubido ? (
            <div className="receipt-upload-success" role="status"><Icon name="check" size={17} /> Comprobante enviado correctamente.</div>
          ) : (
            <div className="receipt-upload-controls">
              <label className="receipt-file-input">
                <Icon name="upload" size={17} />
                <span>{archivoComprobante ? archivoComprobante.name : 'Seleccionar archivo'}</span>
                <input type="file" accept="application/pdf,image/jpeg,image/png,.pdf,.jpg,.jpeg,.png" onChange={(e) => {
                  const archivo = e.target.files?.[0]
                  e.target.value = ''
                  setErrorComprobante('')
                  if (!archivo) return
                  if (archivo.size > 5 * 1024 * 1024) {
                    setArchivoComprobante(null)
                    return setErrorComprobante('El archivo no puede superar los 5 MB.')
                  }
                  if (!['application/pdf', 'image/jpeg', 'image/png'].includes(archivo.type)) {
                    setArchivoComprobante(null)
                    return setErrorComprobante('Selecciona un archivo PDF, JPG o PNG.')
                  }
                  setArchivoComprobante(archivo)
                }} />
              </label>
              <Button disabled={!archivoComprobante || subiendoComprobante} onClick={enviarComprobante}>{subiendoComprobante ? 'Subiendo…' : 'Subir comprobante'}</Button>
              {errorComprobante && <em className="field-error" role="alert">{errorComprobante}</em>}
            </div>
          )}
        </section>
        <Button onClick={() => abrirPedido(pedido.id)}>Ver estado del pedido</Button>
      </main>
    )
  if (!lineas.length)
    return (
      <main className="container page empty-cart">
        <div className="empty-icon"><Icon name="cart" size={42} /></div>
        <h1>Tu carrito está vacío</h1>
        <p>Agrega productos para continuar con la compra.</p>
        <Button onClick={() => go('catalog')}>Explorar catálogo</Button>
      </main>
    )

  const continuar = async () => {
    if (paso === 2 && !direccion.trim()) return setErrorDireccion('La dirección de envío es obligatoria.')
    setErrorDireccion('')
    if (paso < 4) return setPaso(paso + 1)
    const r = await guardarPedido({ id_cliente: cliente.id_cliente, id_usuario: null, id_estado_pedido: 1, direccion_envio: direccion, metodo_pago: pago, lineas })
    if (!r.ok) return aviso(r.mensaje, 'error')
    setCarrito({})
    setPedido({ id: r.dato, pago, total: t.total })
  }
  return (
    <main className="container page checkout-page">
      <div className="page-heading centered compact"><span>CHECKOUT SEGURO</span><h1>Finaliza tu compra</h1></div>
      <div className="steps">
        {['Información', 'Envío', 'Pago', 'Resumen'].map((nombre, i) => (
          <button className={paso >= i + 1 ? 'active' : ''} key={nombre} onClick={() => setPaso(i + 1)}>
            <i>{paso > i + 1 ? <Icon name="check" size={15} /> : i + 1}</i><span>{nombre}</span>
          </button>
        ))}
      </div>
      <div className="checkout-card">
        {paso === 1 && (
          <FormBlock title="Información del cliente" subtitle="Estos datos vienen de tu cuenta. Puedes cambiarlos en Mi cuenta.">
            <div className="review-list">
              <div><span>Nombre</span><strong>{nombreCompleto(cliente)}</strong></div>
              <div><span>Documento</span><strong>{cliente.tipo_documento} {cliente.documento}</strong></div>
              <div><span>Correo</span><strong>{cliente.correo}</strong></div>
              <div><span>Teléfono</span><strong>{cliente.telefono}</strong></div>
            </div>
          </FormBlock>
        )}
        {paso === 2 && (
          <FormBlock title="Dirección de envío" subtitle="¿Dónde quieres recibir tu pedido?">
            <div className="form-grid">
              <label className={`wide ${errorDireccion ? 'has-error' : ''}`}>
                <span>Dirección de envío *</span>
                <input value={direccion} onChange={(e) => setDireccion(e.target.value)} placeholder="Calle 72 # 18-24, Medellín" />
                {errorDireccion && <em className="field-error">{errorDireccion}</em>}
              </label>
            </div>
          </FormBlock>
        )}
        {paso === 3 && (
          <FormBlock title="Método de pago" subtitle="Selecciona una opción para este prototipo visual.">
            <div className="payment-options">
              {METODOS_PAGO_LINEA.map((item) => (
                <button className={pago === item ? 'active' : ''} onClick={() => setPago(item)} key={item}>
                  <i>{item.slice(0, 1)}</i>
                  <span><strong>{item}</strong>Pago seguro</span>
                  <b>{pago === item && <Icon name="check" size={14} />}</b>
                </button>
              ))}
            </div>
            <div className="prototype-note">No se realizará ningún cobro ni redirección bancaria real.</div>
          </FormBlock>
        )}
        {paso === 4 && (
          <FormBlock title="Revisa tu pedido" subtitle="Confirma que la información sea correcta.">
            <div className="review-list">
              <div><span>Cliente</span><strong>{nombreCompleto(cliente)} · {cliente.correo}</strong></div>
              <div><span>Envío</span><strong>{direccion}</strong></div>
              <div><span>Método de pago</span><strong>{pago}</strong></div>
              {lineas.map((l) => (
                <div key={l.id_producto}><span>{l.cantidad} × {l.producto.nombre}</span><strong>{money(l.cantidad * l.precio_unitario)}</strong></div>
              ))}
              <div><span>Subtotal</span><strong>{money(t.subtotal)}</strong></div>
              <div><span>IVA ({IVA_POR_DEFECTO} %)</span><strong>{money(t.iva)}</strong></div>
              <div><span>Total del pedido</span><strong>{money(t.total)}</strong></div>
            </div>
          </FormBlock>
        )}
        <div className="checkout-actions">
          <Button kind="ghost" onClick={() => (paso === 1 ? go('cart') : setPaso(paso - 1))}>← Volver</Button>
          <Button onClick={continuar}>{paso === 4 ? 'Confirmar pedido' : 'Continuar'} <Icon name="arrow" size={17} /></Button>
        </div>
      </div>
    </main>
  )
}

// ---------- Contacto ----------
export function Contacto() {
  const avisar = useAviso()

  const enviarSolicitud = (evento) => {
    evento.preventDefault()
    avisar('El envío de solicitudes aún no está conectado al servicio de soporte.', 'error')
  }

  return (
    <main className="container page support-page">
      <div className="support-hero">
        <span>ESTAMOS PARA AYUDARTE</span>
        <h1>¿Cómo podemos ayudarte?</h1>
        <p>Cuéntanos qué necesitas. Nuestro equipo responderá tu solicitud.</p>
        <small className="support-status">Por confirmar</small>
      </div>
      <div className="support-grid">
        <form className="support-form" onSubmit={enviarSolicitud}>
          <h2>Nueva solicitud</h2>
          <label>
            Tipo de solicitud
            <select name="tipo" defaultValue="Información de devolución">
              <option>Información de devolución</option>
              <option>Información general</option>
            </select>
          </label>
          <label>
            Correo de contacto
            <input type="email" name="correo" placeholder="nombre@correo.com" autoComplete="email" required />
          </label>
          <label>
            Descripción
            <textarea name="descripcion" placeholder="Describe tu solicitud con el mayor detalle posible..." required />
          </label>
          <Button type="submit">Enviar solicitud</Button>
        </form>
        <aside className="support-info">
          <h2>Información útil</h2>
          <div>
            <i><Icon name="check" size={18} /></i>
            <span><strong>Información de devolución</strong>Consulta el estado de tus retornos y el proceso para realizar una devolución.</span>
          </div>
          <div>
            <i><Icon name="refresh" size={18} /></i>
            <span><strong>Información general</strong>Resuelve tus dudas sobre envíos, compras y el funcionamiento de la plataforma.</span>
          </div>
          <div>
            <i><Icon name="headset" size={18} /></i>
            <span><strong>Horario de atención</strong>Lunes a sábado, 8:00 a. m. – 6:00 p. m.</span>
          </div>
        </aside>
      </div>
    </main>
  )
}
