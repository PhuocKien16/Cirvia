import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { moderationRequestId } from '@/features/moderation/application/moderation-request-id'
import type {
  AdminDecision,
  Appeal,
  AppealStatistics,
  Case,
  EnforcementRepository,
  Page,
  Target
} from '../domain/enforcement'

export function createWorkflowState(
  repo: EnforcementRepository,
  session: Readonly<Ref<string | null>>
) {
  const target = shallowRef<Target | null>(null)
  const current = shallowRef<Case | null>(null)
  const history = shallowRef<Page<AdminDecision> | null>(null)
  const appeals = shallowRef<Page<Appeal> | null>(null)
  const appealStatistics = shallowRef<AppealStatistics | null>(null)

  const busy = ref(false)
  const error = ref('')
  const reason = ref('')
  const note = ref('')
  const confirmation = ref('')
  const action = ref('')
  const status = ref('SUBMITTED')
  const targetType = ref<'' | 'POST' | 'COMMENT'>('')
  const keyword = ref('')
  const pageSize = ref(10)

  let epoch = 0
  let retry: { intent: string; key: string } | null = null

  const clear = () => {
    epoch++
    target.value = null
    current.value = null
    history.value = null
    appeals.value = null
    appealStatistics.value = null
    busy.value = false
    error.value = ''
    reason.value = ''
    note.value = ''
    confirmation.value = ''
    action.value = ''
    keyword.value = ''
    targetType.value = ''
    status.value = 'SUBMITTED'
    pageSize.value = 10
    retry = null
  }

  watch(session, clear, { flush: 'sync' })

  const message = (e: unknown) =>
    e instanceof AppError
      ? e.message
      : 'Chưa kết nối được máy chủ. Thử lại sẽ giữ nguyên mã yêu cầu.'

  async function run(work: () => Promise<void>) {
    if (!session.value || busy.value) return
    const n = epoch
    busy.value = true
    error.value = ''
    try {
      await work()
    } catch (e) {
      if (n === epoch) error.value = message(e)
    } finally {
      if (n === epoch) busy.value = false
    }
  }

  async function open(t: Target) {
    clear()
    target.value = t
    const n = epoch
    await run(async () => {
      const [c, h] = await Promise.all([repo.current(t), repo.history(t, 0)])
      if (n === epoch) {
        current.value = c
        history.value = h
      }
    })
  }

  async function historyPage(page: number) {
    const t = target.value
    const n = epoch
    if (t) {
      await run(async () => {
        const h = await repo.history(t, page)
        if (n === epoch) history.value = h
      })
    }
  }

  function key(intent: string) {
    if (retry?.intent !== intent) {
      retry = { intent, key: moderationRequestId() }
    }
    return retry.key
  }

  async function submit() {
    const t = target.value
    const c = current.value
    const n = epoch
    if (!t || !c || !reason.value.trim() || !action.value) return false
    const body = {
      action: action.value,
      expectedRevision: c.revision,
      reason: reason.value.trim(),
      privateNote: note.value.trim(),
      sourceReportId: t.reportId,
      confirmation: confirmation.value || undefined
    }
    let success = false
    await run(async () => {
      await repo.act(t, { ...body, commandKey: key(JSON.stringify([t, body])) })
      if (n !== epoch) return
      retry = null
      reason.value = ''
      note.value = ''
      confirmation.value = ''
      action.value = ''
      const [next, h] = await Promise.all([repo.current(t), repo.history(t, 0)])
      if (n === epoch) {
        current.value = next
        history.value = h
        success = true
      }
    })
    return success && n === epoch
  }

  async function list(page = 0) {
    const n = epoch
    const hasCustomFilter = Boolean(
      targetType.value || keyword.value.trim() || pageSize.value !== 10
    )
    await run(async () => {
      appeals.value = null
      appealStatistics.value = null
      const [p, stats] = await Promise.all([
        hasCustomFilter
          ? repo.appeals(status.value, page, {
              targetType: targetType.value,
              q: keyword.value,
              size: pageSize.value
            })
          : repo.appeals(status.value, page),
        repo.appealStatistics ? repo.appealStatistics().catch(() => null) : Promise.resolve(null)
      ])
      if (n === epoch) {
        appeals.value = p
        appealStatistics.value = stats
      }
    })
  }

  async function review(a: Appeal, outcome: string) {
    if (!reason.value.trim()) return false
    const n = epoch
    const body = {
      expectedRevision: a.appeal.revision,
      outcome,
      reason: reason.value.trim(),
      privateNote: note.value.trim()
    }
    let success = false
    await run(async () => {
      const result = await repo.review(a.appeal.id, {
        ...body,
        commandKey: key(JSON.stringify([a.appeal.id, body]))
      })
      if (result?.appeal?.id !== a.appeal.id || result.appeal.status !== outcome ||
        result.appeal.revision !== a.appeal.revision + 1) {
        throw new AppError('Chưa xác nhận được kết quả xét duyệt. Hãy tải lại hồ sơ.', 'INVALID_RESPONSE')
      }
      if (n === epoch) {
        retry = null
        reason.value = ''
        note.value = ''
        success = true
      }
    })
    if (success) {
      const page = appeals.value
      const lastOnPage = page?.content.length === 1 && status.value === 'SUBMITTED'
      await list(Math.max(0, (page?.number ?? 0) - (lastOnPage ? 1 : 0)))
    }
    return success && n === epoch
  }

  return {
    target,
    current,
    history,
    appeals,
    appealStatistics,
    busy,
    error,
    reason,
    note,
    confirmation,
    action,
    status,
    targetType,
    keyword,
    pageSize,
    open,
    historyPage,
    submit,
    list,
    review,
    clear
  }
}
