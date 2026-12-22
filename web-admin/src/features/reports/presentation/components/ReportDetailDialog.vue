<template>
  <Toast group="report-review" position="top-right" />
  <EnforcementDialog @changed="reload" />

  <AdminDetailDrawer
    :visible="state.id !== null"
    :title="selected ? `Hồ sơ báo cáo #${selected.id}` : 'Chi tiết báo cáo'"
    subtitle="Đối chiếu nội dung bị báo cáo, trạng thái hiển thị và thực hiện quyết định xử lý"
    :dismissable="!state.mutating && !confirmation && post.id === null"
    @update:visible="onDrawerVisible"
  >
    <div
      v-if="state.loading"
      class="loading-rows"
      role="status"
      aria-label="Đang tải chi tiết báo cáo"
    >
      <Skeleton height="4rem" />
      <Skeleton height="10rem" />
      <Skeleton height="6rem" />
    </div>

    <AdminLoadError
      v-else-if="state.error"
      :message="state.error"
      :needs-login="state.needsLogin"
      @retry="reload"
    />

    <template v-else-if="selected">
      <Message
        v-if="state.capabilityChecked && !state.canReview"
        severity="info"
        :closable="false"
      >
        Chức năng xét duyệt báo cáo chưa khả dụng trên máy chủ. Bạn vẫn có thể xem chi tiết.
      </Message>

      <Message
        v-if="state.mutationError && !confirmation"
        severity="warn"
        :closable="false"
      >
        <p>{{ state.mutationError }}</p>
        <p v-if="state.conflicted && !state.needsRefresh">
          Đã tải lại trạng thái mới nhất của báo cáo để tránh ghi đè xung đột.
        </p>
        <Button
          v-if="state.needsRefresh"
          label="Tải lại chi tiết"
          size="small"
          severity="secondary"
          style="margin-top: 8px"
          :disabled="state.mutating"
          @click="reload"
        />
      </Message>

      <!-- Section 1: Report Submission Info -->
      <section class="drawer-section">
        <div class="drawer-section-title">
          <span>1. Thông tin báo cáo từ thành viên</span>
          <ReportStateTag :state="selected.state" />
        </div>
        <dl class="kv-grid">
          <div class="kv-item">
            <dt>Người báo cáo</dt>
            <dd>{{ selected.reporterDisplayName }} (ID #{{ selected.reporterId }})</dd>
          </div>
          <div class="kv-item">
            <dt>Thời gian gửi</dt>
            <dd>{{ contentDate(selected.createdAt) }}</dd>
          </div>
          <div class="kv-item">
            <dt>Lý do phân loại</dt>
            <dd>{{ reportReasonLabel(selected.reason) }}</dd>
          </div>
          <div class="kv-item">
            <dt>Đối tượng</dt>
            <dd>
              {{ selected.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }}
              #{{ selected.targetId ?? '—' }}
            </dd>
          </div>
        </dl>
        <div style="margin-top: 12px">
          <small class="section-sub">Mô tả chi tiết từ người gửi:</small>
          <div class="content-quote">
            {{ selected.detail || 'Người gửi không đính kèm mô tả bổ sung.' }}
          </div>
        </div>
      </section>

      <!-- Section 2: Reported Content & Governance Actions -->
      <section class="drawer-section">
        <div class="drawer-section-title">
          <span>2. Nội dung bị báo cáo</span>
          <ContentStatus
            v-if="state.detail?.targetVisibility"
            :value="state.detail.targetVisibility"
          />
        </div>

        <p class="section-sub" style="margin-bottom: 10px">
          Tác giả: <strong>{{ selected.targetAuthorDisplayName || 'Chưa xác định' }}</strong> ·
          Trạng thái hiển thị của nội dung độc lập với trạng thái đóng báo cáo.
        </p>

        <Message v-if="!targetAvailable" severity="info" :closable="false">
          {{ unavailableContent }}
        </Message>
        <div v-else class="content-quote">{{ state.detail?.targetText }}</div>

        <div class="drawer-actions-bar">
          <Button
            v-if="targetAvailable && state.detail?.targetPostId"
            label="Quyết định ẩn / khôi phục"
            size="small"
            :disabled="state.mutating"
            @click="
              enforcement.open({
                type: selected.targetType,
                id: selected.targetId!,
                postId: state.detail.targetPostId,
                reportId: selected.id
              })
            "
          >
            <template #icon>
              <AdminIcon name="shield" :size="14" />
            </template>
          </Button>

          <Button
            v-if="targetAvailable && state.detail?.targetPostId"
            :label="selected.targetType === 'POST' ? 'Xem bài viết đầy đủ' : 'Xem bài viết gốc'"
            outlined
            size="small"
            :disabled="state.mutating"
            @click="post.open(state.detail.targetPostId)"
          >
            <template #icon>
              <AdminIcon name="external-link" :size="14" />
            </template>
          </Button>

          <Button
            v-if="selected.targetId"
            label="Tra cứu phân tích AI"
            outlined
            severity="secondary"
            size="small"
            :disabled="state.mutating"
            @click="openRelatedAiAnalysis"
          >
            <template #icon>
              <AdminIcon name="moderation" :size="14" />
            </template>
          </Button>

          <Button
            v-if="selected.targetType === 'COMMENT' && state.detail?.targetPostId"
            label="Quản lý bình luận"
            text
            size="small"
            :disabled="state.mutating"
            @click="openComments(state.detail.targetPostId)"
          />
        </div>
      </section>

      <!-- Section 3: Review Status & Decision -->
      <section class="drawer-section">
        <div class="drawer-section-title">
          <span>3. Kết quả xét duyệt báo cáo</span>
        </div>
        <dl class="kv-grid">
          <div class="kv-item">
            <dt>Quản trị viên xử lý</dt>
            <dd>
              {{
                selected.reviewedById ? `Quản trị viên #${selected.reviewedById}` : 'Chưa xử lý'
              }}
            </dd>
          </div>
          <div class="kv-item">
            <dt>Thời điểm cập nhật</dt>
            <dd>{{ contentDate(selected.reviewedAt) }}</dd>
          </div>
        </dl>
        <div v-if="selected.resolutionNote" style="margin-top: 12px">
          <small class="section-sub">Ghi chú xử lý:</small>
          <div class="content-quote">{{ selected.resolutionNote }}</div>
        </div>

        <div
          v-if="auth.isAdmin && state.canReview && actions.length"
          class="decision-footer"
        >
          <Button
            v-for="action in actions"
            :key="action"
            :label="reviewActionLabel(action)"
            :severity="action === 'DISMISSED' ? 'danger' : 'primary'"
            :outlined="action === 'DISMISSED'"
            :disabled="
              state.mutating ||
              state.loading ||
              state.needsRefresh ||
              reports.loading ||
              reports.statsLoading
            "
            @click="prepare(action)"
          />
        </div>
        <p v-else-if="!actions.length" class="terminal-note">
          Báo cáo này đã ở trạng thái kết thúc ({{ reportStateLabel(selected.state) }}).
        </p>
      </section>
    </template>
  </AdminDetailDrawer>

  <!-- Confirmation Dialog for State Transition -->
  <Dialog
    :visible="!!confirmation"
    modal
    header="Xác nhận cập nhật trạng thái báo cáo"
    :style="{ width: '34rem' }"
    :breakpoints="{ '700px': '94vw' }"
    :closable="!state.mutating"
    :close-on-escape="!state.mutating"
    @update:visible="cancel"
  >
    <template v-if="confirmation && selected">
      <p class="confirm-copy">
        Thực hiện <strong>{{ reviewActionLabel(confirmation) }}</strong> cho báo cáo
        <strong>#{{ selected.id }}</strong>?
      </p>
      <p class="section-sub" style="margin-bottom: 14px">
        Lưu ý: Bước này cập nhật trạng thái hồ sơ báo cáo và ghi vào Nhật ký hệ thống; chỉ cập nhật giao diện sau khi Backend xác nhận thành công.
      </p>
      <div class="field" style="margin-bottom: 12px">
        <label for="report-review-note">Ghi chú kết luận xử lý (tùy chọn)</label>
        <Textarea
          id="report-review-note"
          v-model="note"
          rows="4"
          maxlength="1000"
          auto-resize
          :disabled="state.mutating"
          placeholder="Ghi rõ căn cứ hoặc quyết định xử lý..."
        />
        <small class="char-counter">{{ note.length }}/1000 ký tự</small>
      </div>
      <Message v-if="state.mutationError" severity="error" :closable="false">
        <p>{{ state.mutationError }}</p>
        <Button
          v-if="state.needsRefresh"
          label="Tải lại chi tiết"
          severity="secondary"
          size="small"
          style="margin-top: 8px"
          :disabled="state.mutating"
          @click="reload"
        />
      </Message>
    </template>
    <template #footer>
      <Button label="Hủy" severity="secondary" outlined :disabled="state.mutating" @click="cancel" />
      <Button
        label="Xác nhận lưu"
        :severity="confirmation === 'DISMISSED' ? 'danger' : 'primary'"
        :loading="state.mutating"
        :disabled="state.mutating || state.needsRefresh || note.length > 1000"
        @click="confirm"
      />
    </template>
  </Dialog>

  <!-- Full Post Preview Modal -->
  <Dialog
    :visible="post.id !== null"
    modal
    header="Xem bài viết liên quan"
    :style="{ width: '50rem' }"
    :breakpoints="{ '900px': '94vw' }"
    @update:visible="post.close"
  >
    <Skeleton v-if="post.loading" height="8rem" />
    <Message v-else-if="post.error === unavailableContent" severity="info" :closable="false">
      {{ unavailableContent }}
    </Message>
    <AdminLoadError
      v-else-if="post.error"
      :message="post.error"
      :needs-login="post.needsLogin"
      @retry="post.id && post.open(post.id)"
    />
    <PostContent v-else-if="post.post" :post="post.post" />
    <template #footer>
      <Button label="Đóng" outlined severity="secondary" @click="post.close" />
    </template>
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
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import { contentDate } from '@/shared/utils/content-format'
import PostContent from '@/features/posts/presentation/components/PostContent.vue'
import EnforcementDialog from '@/features/enforcement/presentation/EnforcementDialog.vue'
import { useEnforcement } from '@/features/enforcement/application/use-enforcement'
import { useAdminOverviewBadges } from '@/shared/application/use-admin-overview-badges'
import { useReportReview } from '../../application/use-report-review'
import { useReports } from '../../application/use-reports'
import { useReportedPost, unavailableContent } from '../../application/use-reported-post'
import {
  reportReasonLabel,
  reportStateLabel,
  reportTransitions,
  reviewActionLabel,
  type ReportState
} from '../../domain/report'
import ReportStateTag from './ReportStateTag.vue'

const state = useReportReview()
const reports = useReports()
const post = useReportedPost()
const auth = useAuthStore()
const router = useRouter()
const toast = useToast()
const enforcement = useEnforcement()
const { refreshOverview } = useAdminOverviewBadges()

const confirmation = ref<ReportState | null>(null)
const note = ref('')

const selected = computed(() => state.detail?.report ?? null)
const actions = computed(() => (selected.value ? reportTransitions(selected.value.state) : []))
const targetAvailable = computed(
  () =>
    !!selected.value?.targetId &&
    state.detail?.targetVisibility !== 'DELETED' &&
    state.detail?.targetText != null
)

let draftId: number | null = null

watch(
  () => state.id,
  () => {
    confirmation.value = null
    note.value = ''
    draftId = null
  }
)

watch(
  () => state.detail?.report.id,
  (id) => {
    if (id && draftId !== id) {
      note.value = state.detail?.report.resolutionNote ?? ''
      draftId = id
    }
  }
)

function onDrawerVisible(visible: boolean) {
  if (!visible && !state.mutating) {
    state.close()
  }
}

function prepare(action: ReportState) {
  if (
    !state.mutating &&
    !state.needsRefresh &&
    state.canReview &&
    auth.isAdmin &&
    actions.value.includes(action)
  ) {
    state.mutationError = null
    confirmation.value = action
  }
}

function cancel() {
  if (!state.mutating) confirmation.value = null
}

async function reload() {
  if (state.id && !state.mutating) {
    confirmation.value = null
    await state.open(state.id)
  }
}

async function confirm() {
  const action = confirmation.value
  const reportId = selected.value?.id
  if (!action || state.mutating) return
  if (await state.review(action, note.value)) {
    confirmation.value = null
    note.value = state.detail?.report.resolutionNote ?? ''
    void refreshOverview()
    toast.add({
      group: 'report-review',
      severity: 'success',
      summary: 'Đã cập nhật báo cáo',
      detail: `Báo cáo #${reportId}: ${reviewActionLabel(action).toLocaleLowerCase('vi-VN')}.`,
      life: 4500
    })
  } else if (state.conflicted) {
    confirmation.value = null
  }
}

function openComments(postId: number) {
  state.close()
  void router.push({ name: 'comments', query: { postId: String(postId) } })
}

function openRelatedAiAnalysis() {
  if (!selected.value?.targetId) return
  const targetType = selected.value.targetType
  const targetId = String(selected.value.targetId)
  state.close()
  void router.push({
    name: 'moderation',
    query: { tab: 'history', targetType, q: targetId }
  })
}

onBeforeUnmount(() => {
  post.close()
  if (!state.mutating) state.clear()
})
</script>

<style scoped>
.section-sub {
  display: block;
  font-size: 12px;
  color: var(--text-muted);
  margin-bottom: 6px;
  line-height: 1.5;
}
.drawer-actions-bar,
.decision-footer {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
  margin-top: 14px;
}
.terminal-note {
  margin-top: 12px;
  font-size: 12.5px;
  color: var(--text-muted);
}
.char-counter {
  font-size: 11.5px;
  color: var(--text-muted);
  text-align: right;
}
</style>
