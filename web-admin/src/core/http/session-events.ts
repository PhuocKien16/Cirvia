type SessionExpiredHandler = (reason?: string) => void
type StoreCleanupCallback = () => void

let generation = 0
export const sessionGeneration = () => generation
export const TOKEN_KEY = 'cirvia_admin_token'

let expiredHandler: SessionExpiredHandler | null = null
const cleanupCallbacks = new Set<StoreCleanupCallback>()

export function registerSessionExpiredHandler(handler: SessionExpiredHandler | null) {
  expiredHandler = handler
}

export function notifySessionExpired(reason?: string) {
  expiredHandler?.(reason)
}

export function registerAdminStoreCleanup(callback: StoreCleanupCallback): () => void {
  cleanupCallbacks.add(callback)
  return () => cleanupCallbacks.delete(callback)
}

export function runAdminStoreCleanups() {
  generation++
  for (const cleanup of cleanupCallbacks) {
    try {
      cleanup()
    } catch {
      // Never allow one feature cleanup callback to block session clearing
    }
  }
}

export function sanitizeInternalRedirect(target: unknown): string | null {
  if (typeof target !== 'string') return null
  const trimmed = target.trim()
  if (!/^\/(dashboard|users|posts|comments|reports|appeals|moderation|audit)\/?(?:[?#]|$)/.test(trimmed)
    || /[\\\u0000-\u001f]/.test(trimmed)) {
    return null
  }
  return trimmed
}
