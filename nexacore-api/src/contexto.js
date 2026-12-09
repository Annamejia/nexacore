// Usuario que hace la petición, disponible en los servicios sin pasarlo por parámetro
// (lo usan el kárdex y el historial de estados para registrar al responsable).
import { AsyncLocalStorage } from 'node:async_hooks'

export const contexto = new AsyncLocalStorage()

export const usuarioActual = () => contexto.getStore()?.id_usuario ?? null
