<template>
  <section class="surface queue-panel" aria-labelledby="ai-queue-title" :aria-busy="state.queueLoading">
    <div class="table-heading">
      <div>
        <h2 id="ai-queue-title">Hàng đợi kiểm duyệt AI</h2>
        <p v-if="state.queue" class="supporting">
          Toàn hệ thống: <strong>{{ state.queue.counts.queued }}</strong> đang chờ ·
          <strong>{{ state.queue.counts.processing }}</strong> đang xử lý ·
          <strong>{{ state.queue.counts.failed }}</strong> lỗi/chưa hoàn tất ·
          <strong>{{ state.queue.counts.completed }}</strong> hoàn tất
        </p>
      </div>
      <Button
        label="Làm mới hàng đợi"
        outlined
        severity="secondary"
        size="small"
        :loading="state.queueLoading"
        @click="state.loadQueue()"
      >
        <template #icon>
          <AdminIcon name="refresh" :size="14" />
        </template>
      </Button>
    </div>

    <form class="admin-filter-row" @submit.prevent="applyQueueFilter">
      <div class="field" style="min-width: 210px">
        <label for="queue-status">Trạng thái công việc</label>
        <Select
          input-id="queue-status"
          v-model="filters.jobStatus"
          :options="jobStates"
          option-label="label"
          option-value="value"
          placeholder="Mọi trạng thái công việc"
        />
      </div>
      <div class="field" style="min-width: 185px">
        <label for="queue-type">Loại nội dung</label>
        <Select
          input-id="queue-type"
          v-model="filters.targetType"
          :options="types"
          option-label="label"
          option-value="value"
          placeholder="Tất cả nội dung"
        />
      </div>
      <div class="field" style="min-width: 220px; flex: 1; max-width: 300px">
        <label for="queue-model">Model cấu hình</label>
        <InputText
          id="queue-model"
          v-model="filters.model"
          maxlength="200"
          placeholder="omni-moderation-latest"
        />
      </div>
      <Button type="submit" label="Lọc hàng đợi" :disabled="state.queueLoading">
        <template #icon>
          <AdminIcon name="filter" :size="14" />
        </template>
      </Button>
      <Button
        v-if="filters.jobStatus || filters.targetType || filters.model"
        type="button"
        label="Đặt lại"
        text
        severity="secondary"
        :disabled="state.queueLoading"
        @click="resetQueueFilter"
      />
    </form>

    <Message v-if="state.queueError" severity="error" :closable="false">
      {{ state.queueError }}
    </Message>

    <div v-else-if="state.queueLoading" class="loading-rows" role="status" aria-label="Đang tải hàng đợi">
      <Skeleton v-for="n in 4" :key="n" height="3.2rem" />
    </div>

    <template v-else-if="state.queue">
      <DataTable
        :value="state.queue.content"
        data-key="id"
        row-hover
        :table-style="{ minWidth: '58rem' }"
        aria-label="Danh sách công việc AI"
      >
        <template #empty>
          <AdminEmptyState
            icon="sparkles"
            title="Không có công việc AI khớp bộ lọc"
            description="Các công việc kiểm duyệt nội dung mới hoặc đang chờ thử lại sẽ xuất hiện tại đây."
          />
        </template>

        <Column header="Công việc & Nội dung">
          <template #body="{ data }">
            <div class="job-cell">
              <strong>Công việc #{{ data.id }}</strong>
              <span>{{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId }}</span>
            </div>
          </template>
        </Column>

        <Column header="Trạng thái">
          <template #body="{ data }">
            <Tag :value="jobLabel(data.jobStatus)" :severity="jobSeverity(data.jobStatus)" />
            <small v-if="data.errorCode" class="job-sub">{{ providerError(data.errorCode) }}</small>
            <small v-if="data.nextAttemptAt" class="job-sub">
              Thử lại lúc: {{ contentDate(data.nextAttemptAt) }}
            </small>
          </template>
        </Column>

        <Column header="Lượt chạy">
          <template #body="{ data }">
            <strong>#{{ data.attemptCount }}</strong>
          </template>
        </Column>

        <Column field="configuredModel" header="Model" />

        <Column header="Cập nhật gần nhất">
          <template #body="{ data }">
            <span class="muted-cell">{{ contentDate(data.updatedAt) }}</span>
          </template>
        </Column>

        <Column header="Kết quả phân tích">
          <template #body="{ data }">
            <button
              v-if="data.latestAnalysisId"
              type="button"
              class="view-link-btn"
              @click="state.open(data.latestAnalysisId)"
            >
              <span>Xem →</span>
            </button>
            <span v-else class="muted-cell">Chưa có bản lưu</span>
          </template>
        </Column>

        <Column v-if="state.status?.retrySupported" header="Điều phối">
          <template #body="{ data }">
            <Button
              :label="['FAILED', 'COMPLETED'].includes(data.jobStatus) ? 'Phân tích lại' : 'Nhật ký retry'"
              text
              size="small"
              @click="retry.open(data)"
            >
              <template #icon>
                <AdminIcon name="rotate" :size="14" />
              </template>
            </Button>
          </template>
        </Column>
      </DataTable>

      <Paginator
        :first="state.queueParams.page * state.queueParams.size"
        :rows="state.queueParams.size"
        :total-records="state.queue.totalElements"
        :rows-per-page-options="[5, 10, 20]"
        @page="state.loadQueue({ ...state.queueParams, page: $event.page, size: $event.rows })"
      />
    </template>

    <p v-if="state.status && !state.status.retrySupported" class="queue-note">
      Chức năng yêu cầu phân tích lại thủ công yêu cầu bảng lưu trữ V18 trên cơ sở dữ liệu.
    </p>

    <ModerationRetryDialog />
  </section>
</template>

<script setup lang="ts">
import { reactive, watch } from 'vue'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import InputText from 'primevue/inputtext'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import { contentDate } from '@/shared/utils/content-format'
import { useModeration } from '../../application/use-moderation'
import { useModerationRetry } from '../../application/use-moderation-retry'
import ModerationRetryDialog from './ModerationRetryDialog.vue'
import { initialJobQuery } from '../../domain/moderation'
import { jobLabel, providerError, types } from '../moderation-format'

const state = useModeration()
const retry = useModerationRetry()
const filters = reactive({ ...state.queueParams })

watch(
  () => state.queueParams,
  (val) => Object.assign(filters, val),
  { deep: true }
)

const jobStates = [
  { label: 'Mọi trạng thái công việc', value: '' },
  ...['QUEUED', 'PROCESSING', 'FAILED', 'COMPLETED', 'SUPERSEDED'].map((value) => ({
    label: jobLabel(value),
    value
  }))
]

function jobSeverity(status: string) {
  if (status === 'COMPLETED') return 'success'
  if (status === 'FAILED') return 'danger'
  if (status === 'PROCESSING' || status === 'QUEUED') return 'info'
  return 'secondary'
}

function applyQueueFilter() {
  void state.loadQueue({ ...filters, page: 0 })
}

function resetQueueFilter() {
  const clean = initialJobQuery()
  Object.assign(filters, clean)
  void state.loadQueue(clean)
}
</script>

<style scoped>
.queue-panel { padding: 22px 22px 6px; display: grid; gap: 16px; min-width: 0; }
.job-cell { display: grid; gap: 2px; }
.job-cell strong { font-size: 13px; font-weight: 650; }
.job-cell span, .muted-cell { font-size: 12px; color: var(--text-muted); }
.job-sub { display: block; margin-top: 5px; font-size: 11.5px; color: var(--text-muted); max-width: 240px; }
.queue-note { color: var(--text-muted); font-size: 12px; padding-bottom: 14px; }
</style>
