import { describe, it, expect, beforeEach } from 'vitest'
import { AuthMockRepository } from '../src/features/auth/data/auth-mock-repository'

describe('AuthMockRepository', () => {
  let repository: AuthMockRepository

  beforeEach(() => {
    repository = new AuthMockRepository()
  })

  it('returns UP status on checkHealth', async () => {
    const health = await repository.checkHealth()
    expect(health.status).toBe('UP')
    expect(health.application).toBe('Cirvia')
  })

  it('authenticates admin successfully', async () => {
    const session = await repository.login('admin@cirvia.vn', 'Admin@Cirvia2026!')
    expect(session.user.role).toBe('ADMIN')
    expect(session.token).toBeDefined()
  })

  it('authenticates regular user with USER role', async () => {
    const session = await repository.login('user@cirvia.vn', 'User@Cirvia2026!')
    expect(session.user.role).toBe('USER')
  })

  it('rejects invalid credentials', async () => {
    await expect(repository.login('admin@cirvia.vn', 'WrongPassword')).rejects.toThrow()
  })
})

