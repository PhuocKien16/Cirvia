<template>
  <AdminDetailDrawer
    :visible="state.detailId !== null"
    :title="drawerTitle"
    subtitle="Hồ sơ phân tích AI chi tiết · Chỉ quan sát (Quản trị viên quyết định)"
    @update:visible="onVisibleChange"
  >
    <div v-if="state.detailLoading" class="loading-rows" role="status" aria-label="Đang tải chi tiết phân tích AI">
      <Skeleton height="4.5rem" />
      <Skeleton height="9rem" />
      <Skeleton height="8rem" />
    </div>

    <AdminLoadError
      v-else-if="state.detailError"
      :message="state.detailError"
      :needs-login="state.needsLogin"
      @retry="state.detailId && state.open(state.detailId)"
    />

    <template v-else-if="state.detail">
      <!-- Section 1: Content & Source Version -->
      <section class="drawer-section" aria-labelledby="mod-drawer-content">
        <div class="drawer-section-title">
          <span id="mod-drawer-content">1. Nội dung được phân tích</span>
          <div class="tag-cluster">
            <ContentStatus
              v-if="state.detail.analysis.publicationStatus && state.detail.analysis.contentAvailable"
              :value="state.detail.analysis.publicationStatus"
            />
            <Tag
              :value="sourceLabel(state.detail.analysis.sourceState)"
              :severity="state.detail.analysis.sourceCurrent ? 'secondary' : 'warn'"
            />
          </div>
        </div>

        <dl class="kv-grid" style="margin-bottom: 12px">
          <div class="kv-item">
            <dt>Đối tượng</dt>
            <dd>
              {{ state.detail.analysis.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }}
              #{{ state.detail.analysis.targetId }}
            </dd>
          </div>
          <div class="kv-item">
            <dt>Tác giả</dt>
            <dd>{{ state.detail.analysis.authorName || 'Chưa xác định' }}</dd>
          </div>
        </dl>

        <div v-if="state.detail.contentText !== null" class="content-quote">
          {{ state.detail.contentText }}
        </div>
        <Message v-else severity="info" :closable="false">
          {{ sourceMessage(state.detail.analysis.sourceState) }}
        </Message>
      </section>

      <!-- Section 2: AI Result -->
      <section class="drawer-section" aria-labelledby="mod-drawer-ai">
        <div class="drawer-section-title">
          <span id="mod-drawer-ai">2. Kết quả đánh giá AI</span>
          <div class="tag-cluster">
            <Tag
              :value="analysisLabel(state.detail.analysis.analysisStatus)"
              :severity="analysisSeverity(state.detail.analysis.analysisStatus)"
            />
            <Tag value="Chỉ quan sát" severity="info" />
          </div>
        </div>

        <Message v-if="state.detail.analysis.errorCode" severity="warn" :closable="false" style="margin-bottom: 12px">
          {{ providerError(state.detail.analysis.errorCode) }} ({{ state.detail.analysis.errorCode }})
        </Message>

        <dl class="kv-grid">
          <div class="kv-item">
            <dt>Gợi ý AI</dt>
            <dd>{{ actionLabel(state.detail.analysis.recommendedAction) }}</dd>
          </div>
          <div class="kv-item">
            <dt>Mức ưu tiên (Risk Level)</dt>
            <dd>
              <Tag
                v-if="state.detail.analysis.priorityLevel"
                :value="priorityLabel(state.detail.analysis.priorityLevel)"
                :severity="prioritySeverity(state.detail.analysis.priorityLevel)"
              />
              <span v-else>—</span>
            </dd>
          </div>
          <div class="kv-item">
            <dt>Trạng thái gắn cờ Provider</dt>
            <dd>
              {{
                state.detail.analysis.providerFlagged === null
                  ? 'Chưa có kết luận'
                  : state.detail.analysis.providerFlagged
                    ? 'Có gắn cờ'
                    : 'Không gắn cờ'
              }}
            </dd>
          </div>
          <div class="kv-item">
            <dt>Risk Score tổng hợp Cirvia</dt>
            <dd>{{ score(state.detail.analysis.riskPriorityScore) }}</dd>
          </div>
        </dl>

        <p class="signal-note">
          Tín hiệu từng nhóm (0–1) bên dưới là đầu ra nguyên bản từ model kiểm duyệt, không phải xác suất vi phạm hay độ chính xác (%).
        </p>

        <DataTable
          v-if="categoryRows.length"
          :value="categoryRows"
          data-key="name"
          size="small"
          aria-label="Điểm tín hiệu và cờ từng nhóm AI"
        >
          <Column header="Nhóm nội dung">
            <template #body="{ data }">
              <strong>{{ categoryLabel(data.name) }}</strong>
              <small class="cat-code">{{ data.name }}</small>
            </template>
          </Column>
          <Column header="Cờ">
            <template #body="{ data }">
              <Tag
                :value="data.flag === null ? '—' : data.flag ? 'Có' : 'Không'"
                :severity="data.flag ? 'danger' : 'secondary'"
              />
            </template>
          </Column>
          <Column header="Tín hiệu (0–1)">
            <template #body="{ data }">
              <code>{{ probability(data.score) }}</code>
            </template>
          </Column>
        </DataTable>

        <div v-if="state.detail.reasonCodes.length" class="reason-list">
          <Tag
            v-for="reason in state.detail.reasonCodes"
            :key="reason"
            :value="reasonLabel(reason)"
            :title="reason"
            severity="secondary"
          />
        </div>
      </section>

      <!-- Section 3: Technical Information -->
      <section class="drawer-section" aria-labelledby="mod-drawer-tech">
        <div class="drawer-section-title">
          <span id="mod-drawer-tech">3. Thông tin kỹ thuật</span>
          <span>Job #{{ state.detail.analysis.jobId }}</span>
        </div>

        <dl class="kv-grid">
          <div class="kv-item">
            <dt>Model phản hồi / cấu hình</dt>
            <dd>{{ state.detail.analysis.model ?? '—' }} ({{ state.detail.configuredModel }})</dd>
          </div>
          <div class="kv-item">
            <dt>Bộ quy tắc &amp; Redaction</dt>
            <dd>{{ state.detail.analysis.ruleVersion }} · {{ state.detail.redactionVersion }}</dd>
          </div>
          <div class="kv-item">
            <dt>Thời điểm đánh giá</dt>
            <dd>{{ contentDate(state.detail.analysis.evaluatedAt) }}</dd>
          </div>
          <div class="kv-item">
            <dt>HTTP Attempts / Lượt xử lý</dt>
            <dd>
              {{
                state.detail.analysis.errorCode === 'PROVIDER_FAILURE'
                  ? 'Chưa xác nhận'
                  : state.detail.providerAttempts
              }}
              attempt · Lần #{{ state.detail.analysis.analysisAttempt ?? 1 }}
            </dd>
          </div>
          <div class="kv-item">
            <dt>Mã yêu cầu Provider</dt>
            <dd><code>{{ state.detail.providerRequestId ?? '—' }}</code></dd>
          </div>
          <div class="kv-item">
            <dt>SHA-256 Fingerprint phiên bản</dt>
            <dd><code class="fp-code">{{ state.detail.contentFingerprint }}</code></dd>
          </div>
        </dl>
      </section>

      <!-- Section 4: Administrative Workflow -->
      <section class="drawer-section" aria-labelledby="mod-drawer-workflow">
        <div class="drawer-section-title">
          <span id="mod-drawer-workflow">4. Quy trình quản trị</span>
        </div>
        <p class="workflow-copy">
          AI không tự động ẩn nội dung hay khóa tài khoản. Sử dụng các lối tắt dưới đây để đối chiếu báo cáo hoặc thực hiện quyết định kiểm duyệt chính thức.
        </p>
        <div class="workflow-actions">
          <Button
            v-if="state.detail.analysis.postId && state.detail.analysis.contentAvailable"
            :label="state.detail.analysis.sourceCurrent ? 'Xem chi tiết bài viết' : 'Xem bài viết hiện tại'"
            outlined
            size="small"
            @click="$emit('openPost', state.detail.analysis.postId)"
          >
            <template #icon>
              <AdminIcon name="eye" :size="14" />
            </template>
          </Button>

          <Button
            v-if="state.detail.analysis.contentAvailable"
            label="Mở trang quản lý nội dung"
            size="small"
            @click="$emit('manageSource')"
          >
            <template #icon>
              <AdminIcon name="arrow-right" :size="14" />
            </template>
          </Button>

          <Button
            label="Tra cứu báo cáo liên quan"
            outlined
            severity="secondary"
            size="small"
            @click="$emit('openReports', state.detail.analysis.targetType, state.detail.analysis.targetId)"
          >
            <template #icon>
              <AdminIcon name="reports" :size="14" />
            </template>
          </Button>
        </div>
      </section>
    </template>
  </AdminDetailDrawer>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import { contentDate } from '@/shared/utils/content-format'
import { useModeration } from '../../application/use-moderation'
import {
  actionLabel,
  analysisLabel,
  analysisSeverity,
  categoryLabel,
  priorityLabel,
  prioritySeverity,
  probability,
  providerError,
  reasonLabel,
  score,
  sourceLabel,
  sourceMessage
} from '../moderation-format'

defineEmits<{
  openPost: [postId: number]
  manageSource: []
  openReports: [targetType: 'POST' | 'COMMENT', targetId: number]
}>()

const state = useModeration()

const drawerTitle = computed(() => {
  if (!state.detail) return `Bản phân tích AI #${state.detailId ?? ''}`
  const label = state.detail.analysis.targetType === 'POST' ? 'Bài viết' : 'Bình luận'
  return `Phân tích AI #${state.detail.analysis.id} · ${label} #${state.detail.analysis.targetId}`
})

const categoryRows = computed(() =>
  state.detail
    ? Object.entries(state.detail.categoryFlags).map(([name, flag]) => ({
        name,
        flag,
        score: state.detail!.categoryScores[name],
        types: state.detail!.categoryAppliedInputTypes[name] ?? []
      }))
    : []
)

function onVisibleChange(next: boolean) {
  if (!next) {
    state.close()
  }
}
</script>

<style scoped>
.tag-cluster, .reason-list, .workflow-actions {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}
.reason-list { margin-top: 12px; }
.signal-note {
  font-size: 12px;
  color: var(--text-muted);
  margin: 12px 0;
  line-height: 1.5;
}
.cat-code { display: block; font-size: 11px; color: var(--text-muted); }
.fp-code { font-size: 11px; word-break: break-all; }
.workflow-copy {
  font-size: 12.5px;
  color: var(--text-muted);
  line-height: 1.55;
  margin-bottom: 12px;
}
</style>
