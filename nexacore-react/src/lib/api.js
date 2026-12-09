// Cliente HTTP de la API de NexaCore.
// En desarrollo Vite redirige /api y /uploads a http://localhost:3000 (ver vite.config.js),
// así que no hace falta CORS. Para otra URL define VITE_API_URL (ej: https://mi-api.com/api).
const API_BASE = import.meta.env.VITE_API_URL || '/api'
const TOKEN_KEY = 'nexacore_token'

// El token vive en sessionStorage, igual que la sesión: se pierde al cerrar la pestaña.
export function getToken() {
  try { return window.sessionStorage.getItem(TOKEN_KEY) } catch { return null }
}
export function setToken(token) {
  try { if (token) window.sessionStorage.setItem(TOKEN_KEY, token) } catch { /* sin almacenamiento */ }
}
export function clearToken() {
  try { window.sessionStorage.removeItem(TOKEN_KEY) } catch { /* sin almacenamiento */ }
}

export async function apiRequest(endpoint, { method = 'GET', body, headers = {} } = {}) {
  const token = getToken()
  const finalHeaders = {
    ...(body !== undefined && !(body instanceof FormData) ? { 'Content-Type': 'application/json' } : {}),
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...headers,
  }

  let response
  try {
    response = await fetch(`${API_BASE}${endpoint}`, {
      method,
      headers: finalHeaders,
      body: body === undefined ? undefined : body instanceof FormData ? body : JSON.stringify(body),
    })
  } catch {
    throw new Error('No se pudo conectar con el servidor. Verifica que la API esté encendida (npm run dev en nexacore-api).')
  }

  const data = response.status === 204 ? null : await response.json().catch(() => null)
  if (!response.ok) {
    if (response.status === 401 && token) clearToken() // token vencido o inválido
    const error = new Error(data?.error || data?.message || `Error ${response.status}`)
    error.status = response.status
    throw error
  }
  return data
}

export async function apiBlobRequest(endpoint) {
  const token = getToken()
  let response
  try {
    response = await fetch(`${API_BASE}${endpoint}`, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    })
  } catch {
    throw new Error('No se pudo conectar con el servidor. Verifica que la API esté encendida (npm run dev en nexacore-api).')
  }

  if (!response.ok) {
    const data = await response.json().catch(() => null)
    if (response.status === 401 && token) clearToken()
    const error = new Error(data?.error || data?.message || `Error ${response.status}`)
    error.status = response.status
    throw error
  }
  return response.blob()
}
