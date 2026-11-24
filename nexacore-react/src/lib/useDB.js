import { useSyncExternalStore } from 'react'
import { suscribir, obtenerEstado } from './db.js'

// Devuelve el estado actual de la base de datos y vuelve a renderizar al cambiar.
export const useDB = () => useSyncExternalStore(suscribir, obtenerEstado)
