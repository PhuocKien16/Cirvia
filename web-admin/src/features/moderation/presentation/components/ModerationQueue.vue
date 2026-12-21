<template>
  <section class="surface queue-panel" aria-labelledby="ai-queue-title" :aria-busy="state.queueLoading">
    <div class="queue-heading"><h2 id="ai-queue-title">Hàng đợi xử lý</h2><Button label="Tải hàng đợi" icon="pi pi-refresh" text :loading="state.queueLoading" @click="state.loadQueue()" /></div>
    <p v-if="state.queue" class="queue-note">Toàn bộ công việc: {{ state.queue.counts.queued }} đang chờ · {{ state.queue.counts.processing }} đang xử lý · {{ state.queue.counts.failed }} chưa hoàn tất. Số liệu hàng đợi tách khỏi bộ lọc lịch sử bên dưới.</p>
    <form class="queue-filters" @submit.prevent="state.loadQueue({ ...filters, page: 0 })">
      <Select v-model="filters.jobStatus" :options="jobStates" option-label="label" option-value="value" placeholder="Mọi trạng thái công việc" aria-label="Trạng thái công việc" />
      <Select v-model="filters.targetType" :options="types" option-label="label" option-value="value" placeholder="Tất cả nội dung" aria-label="Loại nội dung trong hàng đợi" />
      <InputText v-model="filters.model" maxlength="200" placeholder="Model cấu hình" aria-label="Model trong hàng đợi" />
      <Button type="submit" label="Lọc hàng đợi" outlined :disabled="state.queueLoading" />
    </form>
    <Message v-if="state.queueError" severity="error" :closable="false">{{ state.queueError }}</Message>
    <Skeleton v-else-if="state.queueLoading" height="5rem" aria-label="Đang tải hàng đợi" />
    <template v-else-if="state.queue">
      <DataTable :value="state.queue.content" data-key="id" size="small" :table-style="{ minWidth: '58rem' }" aria-label="Công việc AI thực tế">
        <template #empty>Chưa có công việc khớp bộ lọc.</template>
        <Column header="Công việc"><template #body="{ data }">#{{ data.id }} · {{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId }}</template></Column>
        <Column header="Trạng thái"><template #body="{ data }"><Tag :value="jobLabel(data.jobStatus)" :severity="data.jobStatus === 'FAILED' ? 'warn' : 'secondary'" /><small v-if="data.errorCode">{{ providerError(data.errorCode) }}</small><small v-if="data.nextAttemptAt">Thử lại: {{ contentDate(data.nextAttemptAt) }}</small></template></Column>
        <Column field="attemptCount" header="Lần xử lý" /><Column field="configuredModel" header="Model" />
        <Column header="Cập nhật"><template #body="{ data }">{{ contentDate(data.updatedAt) }}</template></Column>
        <Column header="Kết quả"><template #body="{ data }"><Button v-if="data.latestAnalysisId" label="Xem lần đã lưu" text @click="state.open(data.latestAnalysisId)" /><span v-else>Chưa có kết quả được lưu</span></template></Column>
        <Column v-if="state.status?.retrySupported" header="Yêu cầu Admin"><template #body="{ data }"><Button :label="['FAILED', 'COMPLETED'].includes(data.jobStatus) ? 'Audit / Phân tích lại' : 'Xem audit'" text @click="retry.open(data)" /></template></Column>
      </DataTable>
      <Paginator :first="state.queueParams.page * state.queueParams.size" :rows="state.queueParams.size" :total-records="state.queue.totalElements" :rows-per-page-options="[5, 10, 20]" @page="state.loadQueue({ ...state.queueParams, page: $event.page, size: $event.rows })" />
    </template>
    <p v-if="state.status && !state.status.retrySupported" class="queue-note">Yêu cầu phân tích lại thủ công cần audit bền vững theo đề xuất V18; hiện chưa khả dụng. Hệ thống không tự quét lại nội dung cũ.</p>
    <ModerationRetryDialog />
  </section>
</template>
<script setup lang="ts">
import { reactive } from 'vue'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import InputText from 'primevue/inputtext'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import { contentDate } from '@/shared/utils/content-format'
import { useModeration } from '../../application/use-moderation'
import { useModerationRetry } from '../../application/use-moderation-retry'
import ModerationRetryDialog from './ModerationRetryDialog.vue'
import { initialJobQuery } from '../../domain/moderation'
import { jobLabel, providerError, types } from '../moderation-format'
const state = useModeration(), retry = useModerationRetry(), filters = reactive(initialJobQuery())
const jobStates = [{ label: 'Mọi trạng thái công việc', value: '' }, ...['QUEUED', 'PROCESSING', 'FAILED', 'COMPLETED', 'SUPERSEDED'].map(value => ({ label: jobLabel(value), value }))]
</script>
<style scoped>
.queue-panel { padding: 24px; display: grid; gap: 16px; min-width: 0; }
.queue-heading, .queue-filters { display: flex; gap: 12px; align-items: center; flex-wrap: wrap; }
.queue-heading { justify-content: space-between; }
.queue-note, small { color: var(--text-muted); font-size: 12px; line-height: 1.6; }
small { display: block; margin-top: 6px; max-width: 260px; }
@media (max-width: 767px) { .queue-panel { padding: 16px; } .queue-filters > * { width: 100%; } }
</style>
