-- ==========================================
-- 1. TABLAS BASE / CATÁLOGOS
-- ==========================================

CREATE TABLE categoria (
    id_categoria SERIAL PRIMARY KEY,
    nombre VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE estado_pedido (
    id_estado_pedido SERIAL PRIMARY KEY,
    nombre_estado VARCHAR(50) NOT NULL,
    descripcion VARCHAR(255)
);

CREATE TABLE rol (
    id_rol SERIAL PRIMARY KEY,
    nombre VARCHAR(50) NOT NULL UNIQUE,
    descripcion VARCHAR(255),
    estado VARCHAR(20)
);

CREATE TABLE privilegio (
    id_privilegio SERIAL PRIMARY KEY,
    nombre_privilegio VARCHAR(50) NOT NULL UNIQUE,
    descripcion VARCHAR(255)
);

CREATE TABLE permiso (
    id_permiso SERIAL PRIMARY KEY,
    nombre_permiso VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE cliente (
    id_cliente SERIAL PRIMARY KEY,
    tipo_documento VARCHAR(100),
    documento VARCHAR(30) UNIQUE,
    primer_nombre VARCHAR(100),
    segundo_nombre VARCHAR(100),
    primer_apellido VARCHAR(100),
    segundo_apellido VARCHAR(100),
    correo VARCHAR(100) UNIQUE,
    password VARCHAR(255),
    telefono VARCHAR(20),
    departamento VARCHAR(50),
    municipio VARCHAR(50),
    direccion VARCHAR(150),
    estado VARCHAR(20)
);

CREATE TABLE proveedor (
    id_proveedor SERIAL PRIMARY KEY,
    tipo_persona VARCHAR(50),
    tipo_documento VARCHAR(20),
    numero_documento VARCHAR(30) UNIQUE,
    razon_social VARCHAR(150),
    telefono VARCHAR(20),
    correo VARCHAR(100),
    departamento VARCHAR(50),
    municipio VARCHAR(50),
    direccion VARCHAR(150),
    estado VARCHAR(20)
);

-- ==========================================
-- 2. TABLAS CON DEPENDENCIAS DE PRIMER NIVEL
-- ==========================================

CREATE TABLE producto (
    id_producto SERIAL PRIMARY KEY,
    id_categoria INTEGER REFERENCES categoria(id_categoria),
    codigo_barra VARCHAR(50) UNIQUE,
    nombre VARCHAR(100) NOT NULL,
    descripcion VARCHAR(255),
    stock_min INTEGER,
    stock_max INTEGER,
    existencia_actual INTEGER,
    precio_compra DECIMAL(10, 2),
    precio_venta DECIMAL(10, 2),
    estado VARCHAR(20)
);

CREATE TABLE usuario (
    id_usuario SERIAL PRIMARY KEY,
    id_rol INTEGER REFERENCES rol(id_rol),
    tipo_documento VARCHAR(20),
    numero_documento VARCHAR(30) UNIQUE,
    primer_nombre VARCHAR(100),
    segundo_nombre VARCHAR(100),
    primer_apellido VARCHAR(100),
    segundo_apellido VARCHAR(100),
    correo VARCHAR(100) UNIQUE,
    password VARCHAR(255),
    estado VARCHAR(20)
);

CREATE TABLE rol_permiso (
    id_rol INTEGER REFERENCES rol(id_rol),
    id_permiso INTEGER REFERENCES permiso(id_permiso),
    id_privilegio INTEGER REFERENCES privilegio(id_privilegio),
    PRIMARY KEY (id_rol, id_permiso, id_privilegio)
);

-- ==========================================
-- 3. GALERÍA, PEDIDOS, DEVOLUCIONES Y COMPRAS
-- ==========================================

CREATE TABLE galeria_fotos (
    id_galeria_fotos SERIAL PRIMARY KEY,
    id_producto INTEGER REFERENCES producto(id_producto),
    url_imagen VARCHAR(255),
    texto_alternativo VARCHAR(150),
    fecha_creacion TIMESTAMP
);

CREATE TABLE pedido (
    id_pedido SERIAL PRIMARY KEY,
    id_estado_pedido INTEGER REFERENCES estado_pedido(id_estado_pedido),
    id_cliente INTEGER REFERENCES cliente(id_cliente),
    id_usuario INTEGER REFERENCES usuario(id_usuario),
    fecha_pedido TIMESTAMP,
    fecha_entrega TIMESTAMP,
    direccion_envio VARCHAR(150),
    metodo_pago VARCHAR(50),
    iva DECIMAL(10, 2),
    comprobante_pago VARCHAR(255)
);

ALTER TABLE pedido ADD COLUMN IF NOT EXISTS comprobante_pago VARCHAR(255);

CREATE TABLE detalle_pedido (
    id_producto INTEGER REFERENCES producto(id_producto),
    id_pedido INTEGER REFERENCES pedido(id_pedido),
    cantidad INTEGER,
    precio_unitario DECIMAL(10, 2),
    iva_producto DECIMAL(10, 2),
    PRIMARY KEY (id_pedido, id_producto)
);

CREATE TABLE detalle_devolucion (
    id_detalle_devolucion SERIAL PRIMARY KEY,
    id_pedido INTEGER,
    id_producto INTEGER,
    fecha_devolucion TIMESTAMP,
    motivo VARCHAR(255),
    cantidad INTEGER,
    monto_favor DECIMAL(10, 2),
    estado VARCHAR(20),
    CONSTRAINT fk_devolucion_detalle_pedido
        FOREIGN KEY (id_pedido, id_producto)
        REFERENCES detalle_pedido(id_pedido, id_producto)
);

CREATE TABLE compra (
    id_compra SERIAL PRIMARY KEY,
    id_proveedor INTEGER REFERENCES proveedor(id_proveedor),
    fecha_compra TIMESTAMP,
    iva DECIMAL(10, 2),
    estado VARCHAR(20)
);

CREATE TABLE compra_producto (
    id_compra INTEGER REFERENCES compra(id_compra),
    id_producto INTEGER REFERENCES producto(id_producto),
    cantidad INTEGER,
    precio_unitario DECIMAL(10, 2),
    iva_producto DECIMAL(10, 2),
    PRIMARY KEY (id_compra, id_producto)
);
-- ==========================================
-- 4. EXTENSIONES DEL APLICATIVO MÓVIL
--    (solo agregan columnas y tablas; la web sigue funcionando igual)
-- ==========================================

ALTER TABLE usuario ADD COLUMN IF NOT EXISTS telefono VARCHAR(20);
ALTER TABLE cliente ADD COLUMN IF NOT EXISTS canal_contacto VARCHAR(30);

-- Origen del pedido (Tienda virtual, App móvil o Panel web), datos de envío y motivo de anulación.
ALTER TABLE pedido ADD COLUMN IF NOT EXISTS origen VARCHAR(30);
ALTER TABLE pedido ADD COLUMN IF NOT EXISTS departamento VARCHAR(50);
ALTER TABLE pedido ADD COLUMN IF NOT EXISTS municipio VARCHAR(50);
ALTER TABLE pedido ADD COLUMN IF NOT EXISTS motivo_anulacion VARCHAR(255);

-- Compras con ciclo Pendiente → En tránsito → Recibida (el stock entra al recepcionar).
ALTER TABLE compra ADD COLUMN IF NOT EXISTS motivo_anulacion VARCHAR(255);
ALTER TABLE compra ADD COLUMN IF NOT EXISTS novedad VARCHAR(255);
ALTER TABLE compra ADD COLUMN IF NOT EXISTS fecha_recepcion TIMESTAMP;
ALTER TABLE compra_producto ADD COLUMN IF NOT EXISTS cantidad_recibida INTEGER;

-- Quién cambió el estado de un pedido o de una compra, cuándo y por qué.
CREATE TABLE historial_estado (
    id_historial SERIAL PRIMARY KEY,
    entidad VARCHAR(10) NOT NULL,
    id_registro INTEGER NOT NULL,
    estado VARCHAR(30) NOT NULL,
    fecha TIMESTAMP NOT NULL DEFAULT NOW(),
    id_usuario INTEGER REFERENCES usuario(id_usuario),
    detalle VARCHAR(255)
);

-- Kárdex: cada entrada, salida o ajuste de existencias.
CREATE TABLE movimiento_inventario (
    id_movimiento SERIAL PRIMARY KEY,
    id_producto INTEGER REFERENCES producto(id_producto),
    fecha TIMESTAMP NOT NULL DEFAULT NOW(),
    tipo VARCHAR(10) NOT NULL,
    cantidad INTEGER NOT NULL,
    detalle VARCHAR(150),
    id_usuario INTEGER REFERENCES usuario(id_usuario)
);

-- Archivos subidos (fotos y comprobantes) guardados en la base: en Render el disco se borra al reiniciar.
CREATE TABLE archivo (
    nombre VARCHAR(80) PRIMARY KEY,
    tipo VARCHAR(50) NOT NULL,
    contenido BYTEA NOT NULL,
    publico BOOLEAN NOT NULL DEFAULT FALSE,
    fecha TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Recuperación de contraseña con código de 6 dígitos (vigencia de 30 minutos).
CREATE TABLE recuperacion_clave (
    correo VARCHAR(100) PRIMARY KEY,
    codigo_hash VARCHAR(255) NOT NULL,
    expira TIMESTAMP NOT NULL,
    intentos INTEGER NOT NULL DEFAULT 0
);

-- Bloqueo temporal tras 5 intentos fallidos de inicio de sesión.
CREATE TABLE intento_login (
    correo VARCHAR(100) PRIMARY KEY,
    fallos INTEGER NOT NULL DEFAULT 0,
    bloqueado_hasta TIMESTAMP
);

-- Pedidos de la tienda virtual: el stock se descuenta cuando el administrador los aprueba,
-- no al registrarlos. Los pedidos que ya existían ya habían descontado su stock (TRUE).
ALTER TABLE pedido ADD COLUMN IF NOT EXISTS stock_descontado BOOLEAN NOT NULL DEFAULT TRUE;

-- Mismos estados de compra en la web y en el móvil: Pendiente → En tránsito → Recibida (o Anulada).
-- Las compras que la web registraba como "Registrada" ya habían cargado su stock: quedan Recibidas.
UPDATE compra_producto cp SET cantidad_recibida = cp.cantidad
  FROM compra c WHERE c.id_compra = cp.id_compra AND c.estado = 'Registrada' AND cp.cantidad_recibida IS NULL;
UPDATE compra SET estado = 'Recibida', fecha_recepcion = COALESCE(fecha_recepcion, fecha_compra) WHERE estado = 'Registrada';
