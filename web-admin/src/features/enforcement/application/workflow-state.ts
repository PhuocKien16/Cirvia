import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { moderationRequestId } from '@/features/moderation/application/moderation-request-id'
import type { EnforcementRepository, Target, Case, Page, AdminDecision, Appeal } from '../domain/enforcement'

export function createWorkflowState(repo: EnforcementRepository, session: Readonly<Ref<string | null>>) {
  const target = shallowRef<Target | null>(null), current = shallowRef<Case | null>(null), history = shallowRef<Page<AdminDecision> | null>(null), appeals = shallowRef<Page<Appeal> | null>(null)
  const busy = ref(false), error = ref(''), reason = ref(''), note = ref(''), confirmation = ref(''), action = ref(''), status = ref('SUBMITTED')
  let epoch = 0, retry: { intent: string; key: string } | null = null
  const clear = () => { epoch++; target.value = current.value = history.value = appeals.value = null; busy.value = false; error.value = reason.value = note.value = confirmation.value = action.value = ''; retry = null }
  watch(session, clear, { flush: 'sync' })
  const message = (e: unknown) => e instanceof AppError ? e.message : 'Chưa kết nối được máy chủ. Thử lại sẽ giữ nguyên mã yêu cầu.'
  async function run(work: () => Promise<void>) { if (!session.value || busy.value) return; const n=epoch; busy.value = true; error.value = ''; try { await work() } catch (e) { if(n===epoch)error.value = message(e) } finally { if(n===epoch)busy.value = false } }
  async function open(t: Target) { clear(); target.value = t; const n = epoch; await run(async () => { const [c,h] = await Promise.all([repo.current(t),repo.history(t,0)]); if (n === epoch) { current.value=c; history.value=h } }) }
  async function historyPage(page: number) { const t=target.value,n=epoch; if(t) await run(async()=>{const h=await repo.history(t,page);if(n===epoch)history.value=h}) }
  function key(intent: string) { if (retry?.intent !== intent) retry = { intent, key: moderationRequestId() }; return retry.key }
  async function submit() {
    const t=target.value,c=current.value,n=epoch; if(!t||!c||!reason.value.trim()||!action.value) return false
    const body={ action:action.value,expectedRevision:c.revision,reason:reason.value.trim(),privateNote:note.value.trim(),sourceReportId:t.reportId,confirmation:confirmation.value||undefined }
    let success=false
    await run(async()=>{await repo.act(t,{...body,commandKey:key(JSON.stringify([t,body]))});if(n!==epoch)return;retry=null;reason.value=note.value=confirmation.value=action.value='';const [next,h]=await Promise.all([repo.current(t),repo.history(t,0)]);if(n===epoch){current.value=next;history.value=h;success=true}})
    return success
  }
  async function list(page=0) { const n=epoch; await run(async()=>{const p=await repo.appeals(status.value,page);if(n===epoch)appeals.value=p}) }
  async function review(a: Appeal, outcome: string) {
    if(!reason.value.trim())return false;const n=epoch,body={expectedRevision:a.appeal.revision,outcome,reason:reason.value.trim(),privateNote:note.value.trim()};let success=false
    await run(async()=>{await repo.review(a.appeal.id,{...body,commandKey:key(JSON.stringify([a.appeal.id,body]))});if(n===epoch){retry=null;reason.value=note.value='';success=true}})
    if(success)await list(appeals.value?.number??0);return success
  }
  return {target,current,history,appeals,busy,error,reason,note,confirmation,action,status,open,historyPage,submit,list,review,clear}
}
