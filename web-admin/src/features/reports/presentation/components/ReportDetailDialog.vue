<template>
  <Toast group="report-review" position="top-right" />
  <EnforcementDialog @changed="reload" />
  <Dialog :visible="state.id !== null" modal header="Chi tiết báo cáo" :style="{ width: '48rem' }" :breakpoints="{ '900px': '94vw' }" :closable="!state.mutating && !confirmation && post.id === null" :close-on-escape="!state.mutating && !confirmation && post.id === null" @update:visible="state.close">
    <div v-if="state.loading" class="loading-rows" role="status" aria-label="Đang tải chi tiết báo cáo"><Skeleton height="3rem" /><Skeleton height="12rem" /></div>
    <AdminLoadError v-else-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="reload" />
    <template v-else-if="selected">
      <div class="report-detail-heading"><h2>Báo cáo #{{ selected.id }}</h2><ReportStateTag :state="selected.state" /></div>
      <Message v-if="state.capabilityChecked && !state.canReview" severity="info" :closable="false">Chức năng xét duyệt chưa khả dụng trên máy chủ. Bạn vẫn có thể xem chi tiết.</Message>
      <Message v-if="state.mutationError && !confirmation" severity="warn" :closable="false" class="review-feedback"><p>{{ state.mutationError }}</p><p v-if="state.conflicted && !state.needsRefresh">Đã tải lại trạng thái hiện tại. Hãy xem lại trước khi tiếp tục.</p><Button v-if="state.needsRefresh" label="Làm mới chi tiết" size="small" severity="secondary" :disabled="state.mutating" @click="reload" /></Message>
      <dl class="user-detail report-detail"><dt>Người gửi</dt><dd>{{ selected.reporterDisplayName }} · ID {{ selected.reporterId }}</dd><dt>Lý do</dt><dd>{{ reportReasonLabel(selected.reason) }}</dd><dt>Gửi lúc</dt><dd>{{ contentDate(selected.createdAt) }}</dd><dt>Giải thích</dt><dd class="report-text">{{ selected.detail || 'Không có giải thích thêm' }}</dd></dl>
      <section class="reported-content">
        <div class="reported-content-heading">
          <h3>{{ selected.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ selected.targetId ?? '—' }}</h3>
          <dl v-if="state.detail?.targetVisibility" class="reported-visibility"><dt>Trạng thái nội dung</dt><dd><ContentStatus :value="state.detail.targetVisibility" /></dd></dl>
        </div>
        <p class="report-muted">Trạng thái hiển thị nội dung độc lập với trạng thái xử lý báo cáo.</p>
        <p v-if="selected.targetType === 'COMMENT'" class="report-muted">Trạng thái này thuộc riêng bình luận, không xác nhận trạng thái hiển thị của bài viết hoặc bình luận cha.</p>
        <p class="report-muted">{{ selected.targetAuthorDisplayName || 'Chưa có thông tin tác giả' }}</p>
        <Message v-if="!targetAvailable" severity="info" :closable="false">{{ unavailableContent }}</Message>
        <p v-else class="report-text">{{ state.detail?.targetText }}</p>
        <div v-if="targetAvailable && state.detail?.targetPostId" class="target-actions"><Button label="Quyết định kiểm duyệt" icon="pi pi-shield" :disabled="state.mutating" @click="enforcement.open({type: selected.targetType, id: selected.targetId!, postId: state.detail.targetPostId, reportId: selected.id})" /><Button :label="selected.targetType === 'POST' ? 'Xem bài viết' : 'Xem bài viết liên quan'" icon="pi pi-external-link" outlined size="small" :disabled="state.mutating" @click="post.open(state.detail.targetPostId)" /><Button v-if="selected.targetType === 'COMMENT'" label="Quản lý bình luận của bài" icon="pi pi-comments" text size="small" :disabled="state.mutating" @click="openComments(state.detail.targetPostId)" /></div>
      </section>
      <h3 class="report-review-heading">Thông tin xử lý gần nhất</h3><dl class="user-detail report-detail"><dt>Người xử lý</dt><dd>{{ selected.reviewedById ? `Quản trị viên #${selected.reviewedById}` : 'Chưa ghi nhận' }}</dd><dt>Thời gian</dt><dd>{{ contentDate(selected.reviewedAt) }}</dd><dt>Ghi chú</dt><dd class="report-text">{{ selected.resolutionNote || 'Chưa có ghi chú' }}</dd></dl>
      <p class="report-muted">Dữ liệu chỉ lưu lần xử lý gần nhất, không có lịch sử đầy đủ.</p>
      <p v-if="!actions.length" class="report-terminal">Báo cáo đã kết thúc xử lý.</p>
    </template>
    <template #footer><Button label="Đóng" outlined severity="secondary" :disabled="state.mutating" @click="state.close" /><template v-if="selected && auth.isAdmin && state.canReview"><Button v-for="action in actions" :key="action" :label="reviewActionLabel(action)" :severity="action === 'DISMISSED' ? 'danger' : 'primary'" :disabled="state.mutating || state.loading || state.needsRefresh || reports.loading || reports.statsLoading" @click="prepare(action)" /></template></template>
  </Dialog>
  <Dialog :visible="!!confirmation" modal header="Xác nhận xét duyệt" :style="{ width: '34rem' }" :breakpoints="{ '700px': '94vw' }" :closable="!state.mutating" :close-on-escape="!state.mutating" @update:visible="cancel">
    <template v-if="confirmation && selected"><p class="confirm-copy">{{ reviewActionLabel(confirmation) }} cho báo cáo #{{ selected.id }}?</p><p class="report-muted">Thao tác chỉ cập nhật báo cáo; không tự xóa/ẩn nội dung hoặc khóa tài khoản. Báo cáo đã kết thúc không được mở lại tại đây.</p><div class="review-note field"><label for="report-review-note">Ghi chú xử lý</label><Textarea id="report-review-note" v-model="note" rows="4" maxlength="1000" auto-resize :disabled="state.mutating" /><small>{{ note.length }}/1000 ký tự</small></div><Message v-if="state.mutationError" severity="error" :closable="false"><p>{{ state.mutationError }}</p><Button v-if="state.needsRefresh" label="Làm mới chi tiết" severity="secondary" size="small" :disabled="state.mutating" @click="reload" /></Message></template>
    <template #footer><Button label="Hủy" severity="secondary" outlined :disabled="state.mutating" @click="cancel" /><Button label="Xác nhận" :severity="confirmation === 'DISMISSED' ? 'danger' : 'primary'" :loading="state.mutating" :disabled="state.mutating || state.needsRefresh || note.length > 1000" @click="confirm" /></template>
  </Dialog>
  <Dialog :visible="post.id !== null" modal header="Nội dung được báo cáo" :style="{ width: '50rem' }" :breakpoints="{ '900px': '94vw' }" @update:visible="post.close">
    <Skeleton v-if="post.loading" height="8rem" /><Message v-else-if="post.error === unavailableContent" severity="info" :closable="false">{{ unavailableContent }}</Message><AdminLoadError v-else-if="post.error" :message="post.error" :needs-login="post.needsLogin" @retry="post.id && post.open(post.id)" /><PostContent v-else-if="post.post" :post="post.post" />
    <template #footer><Button label="Đóng" outlined severity="secondary" @click="post.close" /></template>
  </Dialog>
</template>
<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/app/stores/auth'
import Button from 'primevue/button'
import Dialog from 'primevue/dialog'
import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import Textarea from 'primevue/textarea'
import Toast from 'primevue/toast'
import { useToast } from 'primevue/usetoast'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import { contentDate } from '@/shared/utils/content-format'
import PostContent from '@/features/posts/presentation/components/PostContent.vue'
import { useReportReview } from '../../application/use-report-review'
import { useReports } from '../../application/use-reports'
import { useReportedPost, unavailableContent } from '../../application/use-reported-post'
import { reportReasonLabel, reportTransitions, reviewActionLabel, type ReportState } from '../../domain/report'
import ReportStateTag from './ReportStateTag.vue'
const state = useReportReview(), reports = useReports(), post = useReportedPost(), auth = useAuthStore(), router = useRouter(), toast = useToast()
import EnforcementDialog from '@/features/enforcement/presentation/EnforcementDialog.vue'
import { useEnforcement } from '@/features/enforcement/application/use-enforcement'
const enforcement = useEnforcement()
const confirmation = ref<ReportState | null>(null), note = ref('')
const selected = computed(() => state.detail?.report ?? null)
const actions = computed(() => selected.value ? reportTransitions(selected.value.state) : [])
const targetAvailable = computed(() => !!selected.value?.targetId && state.detail?.targetVisibility !== 'DELETED' && state.detail?.targetText != null)
let draftId: number | null = null
watch(() => state.id, () => { confirmation.value = null; note.value = ''; draftId = null })
watch(() => state.detail?.report.id, id => { if (id && draftId !== id) { note.value = state.detail?.report.resolutionNote ?? ''; draftId = id } })
function prepare(action: ReportState) { if (!state.mutating && !state.needsRefresh && state.canReview && auth.isAdmin && actions.value.includes(action)) { state.mutationError = null; confirmation.value = action } }
function cancel() { if (!state.mutating) confirmation.value = null }
async function reload() { if (state.id && !state.mutating) { confirmation.value = null; await state.open(state.id) } }
async function confirm() {
  const action = confirmation.value
  const reportId = selected.value?.id
  if (!action || state.mutating) return
  if (await state.review(action, note.value)) {
    confirmation.value = null; note.value = state.detail?.report.resolutionNote ?? ''
    toast.add({ group: 'report-review', severity: 'success', summary: 'Đã cập nhật báo cáo', detail: `Báo cáo #${reportId}: ${reviewActionLabel(action).toLocaleLowerCase('vi-VN')}.`, life: 4500 })
  } else if (state.conflicted) confirmation.value = null
}
function openComments(postId: number) { state.close(); router.push({ name: 'comments', query: { postId } }) }
onBeforeUnmount(() => { post.close(); if (!state.mutating) state.clear() })
</script>
<style scoped>
.report-detail-heading { display: flex; flex-wrap: wrap; justify-content: space-between; gap: 12px; margin-bottom: 22px; }
.report-detail-heading h2 { font-size: 20px; }
.report-text { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.7; }
.report-muted { color: var(--text-muted); font-size: 12px; line-height: 1.7; }
.reported-content { background: var(--bg-color); padding: 18px; border-radius: 10px; margin-bottom: 22px; }
.reported-content h3, .report-review-heading { font-size: 15px; margin-bottom: 12px; }
.reported-content-heading { display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center; gap: 8px 16px; margin-bottom: 12px; }
.reported-content-heading h3 { margin-bottom: 0; }
.reported-visibility { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.reported-visibility dt { color: var(--text-muted); font-size: 12px; }
.reported-content .report-text { margin: 12px 0 16px; font-size: 14px; }
.target-actions { display: flex; flex-wrap: wrap; gap: 8px; }
.review-note { margin: 20px 0; }
.review-note small { color: var(--text-muted); text-align: right; }
.review-feedback { margin-bottom: 20px; }
.review-feedback .p-button { margin-top: 10px; }
.report-terminal { color: var(--text-muted); margin-top: 16px; font-size: 13px; }
</style>
