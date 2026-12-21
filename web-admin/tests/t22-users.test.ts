import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { createAdminUsersState } from '../src/features/users/application/admin-users-state'
import { filterUsers, userStatistics, type AdminUser, type AdminUsersRepository } from '../src/features/users/domain/admin-user'
import { AdminUsersApiRepository, parseAdminUser } from '../src/features/users/data/admin-users-api-repository'
import { httpClient } from '../src/core/http/client'

vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn(), patch: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'http://api.test/api/v1' } }))

const account = (id: number, status: AdminUser['status'] = 'ACTIVE', role: AdminUser['role'] = 'USER'): AdminUser => ({
  id, displayName: id === 1 ? 'Nguyễn Phước Kiên' : `Tài khoản thử ${id}`, email: `${id}@t22.test`,
  role, status, createdAt: null, bio: null, avatarId: null
})
function deferred<T>() {
  let resolve!: (value: T) => void, reject!: (reason: unknown) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}
function fixture() {
  const repository: AdminUsersRepository = {
    list: vi.fn(async () => [account(1), account(2, 'SUSPENDED'), account(3, 'ACTIVE', 'ADMIN')]),
    supportsStatusChange: vi.fn(async () => true),
    updateStatus: vi.fn(async (id, status) => account(id, status))
  }
  const key = ref<string | null>('admin-A')
  const state = createAdminUsersState(repository, key)
  return { repository, key, state }
}

describe('T22 full dataset and session safety', () => {
  it('computes totals from the complete dataset, independently of local filter/page', async () => {
    const f = fixture()
    await f.state.load()
    expect(f.state.statistics.value).toEqual({ total: 3, active: 2, suspended: 1, admins: 1 })
    expect(filterUsers(f.state.users.value, 'phuoc', null).map(user => user.id)).toEqual([1])
    expect(filterUsers(f.state.users.value, '', 'SUSPENDED').map(user => user.id)).toEqual([2])
    expect(f.state.statistics.value?.total).toBe(3)
    expect(userStatistics(Array.from({ length: 135 }, (_, index) => account(index + 1))).total).toBe(135)
    f.state.dispose()
  })
  it('deduplicates dashboard/list requests and caches only a completed load', async () => {
    const f = fixture(), result = deferred<AdminUser[]>()
    vi.mocked(f.repository.list).mockReturnValue(result.promise)
    const first = f.state.load(), second = f.state.load()
    expect(first).toBe(second)
    expect(f.repository.list).toHaveBeenCalledTimes(1)
    result.resolve([account(9)])
    await first
    await f.state.load()
    expect(f.repository.list).toHaveBeenCalledTimes(1)
    await f.state.load(true)
    expect(f.repository.list).toHaveBeenCalledTimes(2)
    f.state.dispose()
  })
  it('drops late A data immediately when account B starts', async () => {
    const f = fixture(), old = deferred<AdminUser[]>()
    vi.mocked(f.repository.list).mockReturnValueOnce(old.promise).mockResolvedValueOnce([account(8)])
    const a = f.state.load()
    f.key.value = 'admin-B'
    expect(f.state.users.value).toEqual([])
    await f.state.load()
    old.resolve([account(1)])
    await a
    expect(f.state.users.value.map(user => user.id)).toEqual([8])
    f.state.dispose()
  })
  it('does not let a late A error clear B data or display A error', async () => {
    const f = fixture(), old = deferred<AdminUser[]>()
    vi.mocked(f.repository.list).mockReturnValueOnce(old.promise).mockResolvedValueOnce([account(8)])
    const a = f.state.load()
    f.key.value = 'admin-B'
    await f.state.load()
    old.reject(new AppError('A-only failure', 'FORBIDDEN'))
    await a
    expect(f.state.users.value[0].id).toBe(8)
    expect(f.state.error.value).toBeNull()
    f.state.dispose()
  })
  it('clears private records/counts on denial and supports retry after network error', async () => {
    const f = fixture()
    await f.state.load()
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Denied', 'FORBIDDEN'))
    await f.state.load(true)
    expect(f.state.users.value).toEqual([])
    expect(f.state.statistics.value).toBeNull()
    expect(f.state.needsLogin.value).toBe(true)
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Network Error', 'NETWORK_ERROR'))
    await f.state.load(true)
    expect(f.state.loaded.value).toBe(false)
    expect(f.state.error.value).toContain('kết nối')
    await f.state.load(true)
    expect(f.state.statistics.value?.total).toBe(3)
    f.key.value = null
    expect(f.state.statistics.value).toBeNull()
    f.state.dispose()
  })
  it('still loads read data when deployed server does not advertise the new API', async () => {
    const f = fixture()
    vi.mocked(f.repository.supportsStatusChange).mockRejectedValue(new Error('docs unavailable'))
    await f.state.load()
    expect(f.state.users.value.length).toBe(3)
    expect(f.state.canChangeStatus.value).toBe(false)
    expect(await f.state.changeStatus(1, 'SUSPENDED')).toBe(false)
    expect(f.repository.updateStatus).not.toHaveBeenCalled()
    f.state.dispose()
  })
})

describe('T22 confirmed status mutations', () => {
  it('serializes refresh and status changes so a late list cannot overwrite confirmed state', async () => {
    const f = fixture(), refresh = deferred<AdminUser[]>(), update = deferred<AdminUser>()
    await f.state.load()
    vi.mocked(f.repository.list).mockReturnValueOnce(refresh.promise)
    const loading = f.state.load(true)
    expect(await f.state.changeStatus(1, 'SUSPENDED')).toBe(false)
    expect(f.repository.updateStatus).not.toHaveBeenCalled()
    refresh.resolve([account(1)])
    await loading
    vi.mocked(f.repository.updateStatus).mockReturnValueOnce(update.promise)
    const changing = f.state.changeStatus(1, 'SUSPENDED')
    await f.state.load(true)
    expect(f.repository.list).toHaveBeenCalledTimes(2)
    update.resolve(account(1, 'SUSPENDED'))
    expect(await changing).toBe(true)
    expect(f.state.users.value[0].status).toBe('SUSPENDED')
    f.state.dispose()
  })
  it('prevents duplicate submits, updates counts/detail only after success', async () => {
    const f = fixture(), result = deferred<AdminUser>()
    await f.state.load()
    vi.mocked(f.repository.updateStatus).mockReturnValue(result.promise)
    const change = f.state.changeStatus(1, 'SUSPENDED')
    expect(await f.state.changeStatus(1, 'SUSPENDED')).toBe(false)
    expect(f.repository.updateStatus).toHaveBeenCalledTimes(1)
    expect(f.state.users.value[0].status).toBe('ACTIVE')
    result.resolve(account(1, 'SUSPENDED'))
    expect(await change).toBe(true)
    expect(f.state.statistics.value).toEqual({ total: 3, active: 1, suspended: 2, admins: 1 })
    f.state.dispose()
  })
  it('preserves real state on failure and never submits ADMIN/no-op changes', async () => {
    const f = fixture()
    await f.state.load()
    expect(await f.state.changeStatus(3, 'SUSPENDED')).toBe(false)
    expect(await f.state.changeStatus(1, 'ACTIVE')).toBe(false)
    vi.mocked(f.repository.updateStatus).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    expect(await f.state.changeStatus(1, 'SUSPENDED')).toBe(false)
    expect(f.state.users.value[0].status).toBe('ACTIVE')
    expect(f.state.mutating.value).toBe(false)
    expect(f.state.mutationError.value).toContain('làm mới')
    f.state.dispose()
  })
  it('ignores an old-account mutation and clears all private state on auth failure', async () => {
    const f = fixture(), result = deferred<AdminUser>()
    await f.state.load()
    vi.mocked(f.repository.updateStatus).mockReturnValueOnce(result.promise)
    const old = f.state.changeStatus(1, 'SUSPENDED')
    f.key.value = 'admin-B'
    await f.state.load()
    result.resolve(account(1, 'SUSPENDED'))
    expect(await old).toBe(false)
    expect(f.state.users.value[0].status).toBe('ACTIVE')
    vi.mocked(f.repository.updateStatus).mockRejectedValue(new AppError('Expired', 'FORBIDDEN'))
    expect(await f.state.changeStatus(1, 'SUSPENDED')).toBe(false)
    expect(f.state.users.value).toEqual([])
    expect(f.state.needsLogin.value).toBe(true)
    f.state.dispose()
  })
})

describe('T22 verified API projection', () => {
  beforeEach(() => { vi.clearAllMocks(); vi.stubGlobal('window', { location: { origin: 'http://admin.test' } }) })
  afterEach(() => vi.unstubAllGlobals())
  it('projects only safe fields, supports missing optional values, rejects unknown roles/statuses', () => {
    expect(parseAdminUser({ ...account(1), passwordHash: 'not-for-ui', token: 'not-for-ui' })).toEqual(account(1))
    expect(() => parseAdminUser({ ...account(1), role: 'OWNER' })).toThrow(AppError)
    expect(() => parseAdminUser({ ...account(1), status: 'UNKNOWN' })).toThrow(AppError)
    expect(() => parseAdminUser({ ...account(1), id: -1 })).toThrow(AppError)
  })
  it('uses the exact complete list contract, never a partial paginated response', async () => {
    const repository = new AdminUsersApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: [account(1)] })
    expect(await repository.list()).toEqual([account(1)])
    expect(httpClient.get).toHaveBeenCalledWith('/admin/users', expect.any(Object))
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { content: [account(1)], totalElements: 30 } })
    await expect(repository.list()).rejects.toThrow(AppError)
  })
  it('recognizes an empty legacy 403 and rejects mismatched mutation results', async () => {
    const repository = new AdminUsersApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 403, data: '' })
    await expect(repository.list()).rejects.toMatchObject({ code: 'FORBIDDEN' })
    vi.mocked(httpClient.patch).mockResolvedValueOnce({ status: 200, data: account(2, 'SUSPENDED') })
    await expect(repository.updateStatus(1, 'SUSPENDED')).rejects.toMatchObject({ code: 'INVALID_RESPONSE' })
  })
  it('only enables status changes when the running OpenAPI declares the PATCH operation', async () => {
    const repository = new AdminUsersApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: {} } })
    expect(await repository.supportsStatusChange()).toBe(false)
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: { '/api/v1/admin/users/{id}/status': { patch: {} } } } })
    expect(await repository.supportsStatusChange()).toBe(true)
    expect(httpClient.get).toHaveBeenLastCalledWith('http://api.test/v3/api-docs', expect.any(Object))
  })
})
