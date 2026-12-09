// Módulos (tabla Permiso) × acciones (tabla Privilegio) que tienen sentido en cada módulo.
export const PERMISOS_VALIDOS = {
  Dashboard: ['Consultar'],
  Categorías: ['Consultar', 'Crear', 'Editar', 'Eliminar'],
  Productos: ['Consultar', 'Crear', 'Editar', 'Cambiar estado'],
  Proveedores: ['Consultar', 'Crear', 'Editar', 'Cambiar estado'],
  Compras: ['Consultar', 'Crear', 'Editar', 'Anular'],
  Pedidos: ['Consultar', 'Crear', 'Editar', 'Cambiar estado'],
  Clientes: ['Consultar', 'Crear', 'Editar', 'Cambiar estado', 'Historial de compras'],
  Devoluciones: ['Consultar', 'Crear', 'Cambiar estado'],
  Usuarios: ['Consultar', 'Crear', 'Editar', 'Cambiar estado'],
  Roles: ['Consultar', 'Crear', 'Editar', 'Cambiar estado'],
}

export const PRIVILEGIOS = [
  ['Consultar', 'Ver listados y detalle'],
  ['Crear', 'Registrar nuevos registros'],
  ['Editar', 'Modificar registros existentes'],
  ['Cambiar estado', 'Activar, desactivar o cambiar el estado'],
  ['Eliminar', 'Eliminar registros sin movimientos'],
  ['Anular', 'Anular y revertir el movimiento'],
  ['Historial de compras', 'Consultar las compras de un cliente'],
]

export const ESTADOS_PEDIDO = [
  ['Pendiente', 'Pedido recibido, en validación'],
  ['En proceso', 'Pedido en alistamiento o en camino'],
  ['Entregado', 'Pedido entregado al cliente'],
  ['Cancelado', 'Pedido cancelado; el stock se devolvió'],
  ['Aprobada', 'Pago verificado; pedido aprobado para alistar'],
]
// Los ids siguen el orden de la lista (Aprobada llegó después con el aplicativo móvil, por eso es el 5).
// Flujo: Pendiente → Aprobada → En proceso → Entregado (Finalizada en el móvil); Cancelado mientras no esté entregado.
export const ESTADO = { PENDIENTE: 1, EN_PROCESO: 2, ENTREGADO: 3, CANCELADO: 4, APROBADA: 5 }
export const ORIGENES_PEDIDO = ['Tienda virtual', 'App móvil', 'Panel web']
export const ESTADOS_COMPRA = ['Pendiente', 'En tránsito', 'Recibida', 'Registrada', 'Anulada']
export const ESTADOS_DEVOLUCION = ['Pendiente', 'En proceso', 'Finalizada', 'Rechazada']
export const METODOS_PAGO = ['Efectivo', 'PSE', 'Nequi', 'Tarjeta de crédito']