import { onScopeDispose, ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { AuditApiRepository } from '../data/audit-api-repository'
import type { AuditEvent, AuditPage, AuditQuery, AuditRepository } from '../domain/audit'

const message = (err: unknown) => err instanceof AppError ? err.message : 'Không thể tải nhật ký. Vui lòng thử lại.'

export function createAuditState(repo: AuditRepository, session: Readonly<Ref<string | null>>) {
  const page = shallowRef<AuditPage | null>(null)
  const detail = shallowRef<AuditEvent | null>(null)
  const loading = ref(false), error = ref(''), detailError = ref(''), key = ref('')
  const query = shallowRef<AuditQuery>({ page: 0, size: 20 })
  let listId = 0, detailId = 0

  function close() {
    ++detailId
    key.value = detailError.value = ''
    detail.value = null
  }

  function clear() {
    ++listId
    close()
    page.value = null
    query.value = { page: 0, size: 20 }
    loading.value = false
    error.value = ''
  }
  watch(session, clear, { flush: 'sync' })

  async function load(params = query.value) {
    if (!session.value) return
    const id = ++listId
    close()
    page.value = null
    loading.value = true
    error.value = ''
    query.value = { ...params }
    try {
      const result = await repo.list(params)
      if (id === listId) page.value = result
    } catch (err) {
      if (id === listId) error.value = message(err)
    } finally {
      if (id === listId) loading.value = false
    }
  }

  async function open(eventKey: string) {
    if (!session.value) return
    close()
    const id = detailId
    key.value = eventKey
    try {
      const event = await repo.detail(eventKey)
      if (id === detailId) detail.value = event
    } catch (err) {
      if (id === detailId) detailError.value = message(err)
    }
  }

  return { page, query, loading, error, key, detail, detailError, load, open, close, clear }
}

export function useAudit() {
  const state = createAuditState(new AuditApiRepository(), adminContentSession())
  onScopeDispose(state.clear)
  return state
}
