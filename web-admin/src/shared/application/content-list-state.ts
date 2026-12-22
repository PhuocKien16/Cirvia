import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import type { ContentQuery, ContentRepository, ContentRow } from '@/shared/domain/content-page'
export function createContentListState<T extends ContentRow>(repository: ContentRepository<T>, session: Readonly<Ref<string | null>>) {
  const items = shallowRef<T[]>([]), params = shallowRef<ContentQuery>({ page: 0, size: 10, q: '', visibility: null })
  const total = ref(0), loading = ref(false), loaded = ref(false), canDelete = ref(false), mutating = ref(false), needsLogin = ref(false)
  const error = ref<string | null>(null), mutationError = ref<string | null>(null)
  let epoch = 0, pending: Promise<void> | null = null, signature = ''
  const authorizedFailure = (failure: unknown) => failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
  function clear() {
    params.value = { page: 0, size: 10, q: '', visibility: null }
    epoch++; pending = null; signature = ''; items.value = []; total.value = 0; loaded.value = loading.value = mutating.value = canDelete.value = needsLogin.value = false
    error.value = mutationError.value = null
  }
  const stop = watch(session, clear, { flush: 'sync' })
  const current = (generation: number, key: string | null) => generation === epoch && !!key && key === session.value
  function load(query = params.value, force = false): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    if (mutating.value) return Promise.resolve()
    const next = JSON.stringify(query)
    if (next === signature && pending) return pending
    if (next === signature && loaded.value && !force) return Promise.resolve()
    const generation = ++epoch, key = session.value
    params.value = { ...query }; signature = next; loading.value = true; loaded.value = false
    items.value = []; total.value = 0; error.value = null; canDelete.value = false
    const request = (async () => {
      try {
        const [page, deletion] = await Promise.all([repository.list(query), repository.supportsDeletion().catch(() => false)])
        if (!current(generation, key)) return
        const lastPage = Math.max(0, page.totalPages - 1)
        if (query.page > lastPage) {
          pending = null
          await load({ ...query, page: lastPage }, true)
          return
        }
        items.value = page.content; total.value = page.totalElements; canDelete.value = deletion; loaded.value = true; needsLogin.value = false
      } catch (failure) {
        if (!current(generation, key)) return
        needsLogin.value = authorizedFailure(failure)
        error.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Không thể tải nội dung. Kiểm tra kết nối và thử lại.'
      } finally { if (current(generation, key)) { loading.value = false; pending = null } }
    })()
    pending = request
    return request
  }
  async function remove(item: T) {
    if (!session.value || loading.value || !loaded.value || mutating.value || !canDelete.value || item.visibility === 'DELETED') return false
    const target = items.value.find(row => row.id === item.id)
    if (!target || target !== item) return false
    const generation = epoch, key = session.value
    mutating.value = true; mutationError.value = null
    try {
      await repository.remove(target)
      if (!current(generation, key)) return false
      mutating.value = false
      await load(params.value, true)
      return key === session.value
    } catch (failure) {
      if (!current(generation, key)) return false
      if (authorizedFailure(failure)) { clear(); needsLogin.value = true; error.value = (failure as AppError).message }
      else mutationError.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Chưa xác nhận được thao tác xóa. Hãy làm mới để đối chiếu trước khi thử lại.'
      return false
    } finally { if (current(generation, key)) mutating.value = false }
  }
  return { items, params, total, loading, loaded, canDelete, mutating, needsLogin, error, mutationError, clear, load, remove, dispose: stop }
}
