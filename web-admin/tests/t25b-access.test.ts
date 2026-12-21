import { beforeEach, describe, expect, it, vi } from 'vitest'

const session = vi.hoisted(() => ({
  token: 'test-admin-session' as string | null,
  isInitialized: true,
  isAuthenticated: true,
  isAdmin: true,
  verifySession: vi.fn(),
  logout: vi.fn()
}))

vi.mock('../src/app/stores/auth', () => ({ useAuthStore: () => session }))
vi.mock('vue-router', async () => {
  const actual = await vi.importActual<typeof import('vue-router')>('vue-router')
  return { ...actual, createWebHistory: actual.createMemoryHistory }
})

// Exercise the production route table and guard; only browser history and the session source are substituted.
import router from '../src/app/router'

function clearSession() {
  session.token = null
  session.isAuthenticated = false
  session.isAdmin = false
  session.isInitialized = true
}

beforeEach(async () => {
  vi.resetAllMocks()
  Object.assign(session, { token: 'test-admin-session', isInitialized: true, isAuthenticated: true, isAdmin: true })
  session.logout.mockImplementation(async () => { clearSession() })
  await router.replace('/dashboard')
})

describe('T25B protected navigation', () => {
  it('allows an initialized ADMIN to open the moderation scaffold', async () => {
    await router.push('/moderation')
    expect(router.currentRoute.value.name).toBe('moderation')
    expect(session.verifySession).not.toHaveBeenCalled()
  })

  it('preserves navigation to the existing W1 and T22–T24 pages', async () => {
    for (const name of ['users', 'posts', 'comments', 'reports', 'dashboard']) {
      await router.push(`/${name}`)
      expect(router.currentRoute.value.name).toBe(name)
    }
  })

  it('redirects an anonymous direct visit to login', async () => {
    clearSession()
    await router.push('/moderation')
    expect(router.currentRoute.value.name).toBe('login')
  })

  it('logs out an authenticated non-ADMIN before redirecting to login', async () => {
    session.isAdmin = false
    await router.push('/moderation')
    expect(session.logout).toHaveBeenCalledOnce()
    expect(router.currentRoute.value.name).toBe('login')
  })

  it('verifies an uninitialized expired session and denies entry', async () => {
    Object.assign(session, { token: 'test-expired-session', isInitialized: false, isAuthenticated: false, isAdmin: false })
    session.verifySession.mockImplementation(async () => { clearSession(); return false })
    await router.push('/moderation')
    expect(session.verifySession).toHaveBeenCalledOnce()
    expect(router.currentRoute.value.name).toBe('login')
  })

  it('allows entry after a refreshed ADMIN session is verified', async () => {
    Object.assign(session, { isInitialized: false, isAuthenticated: false, isAdmin: false })
    session.verifySession.mockImplementation(async () => {
      Object.assign(session, { isInitialized: true, isAuthenticated: true, isAdmin: true })
      return true
    })
    await router.push('/moderation')
    expect(session.verifySession).toHaveBeenCalledOnce()
    expect(router.currentRoute.value.name).toBe('moderation')
  })
})
