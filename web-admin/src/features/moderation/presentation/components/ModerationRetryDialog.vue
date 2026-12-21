<template>
  <Dialog :visible="retry.job !== null" modal header="Audit và phân tích lại" :style="{ width: '48rem' }" :breakpoints="{ '960px': '94vw' }" @update:visible="close">
    <div v-if="retry.job" class="retry-panel">
      <h2>Công việc #{{ retry.job.id }} · lần xử lý {{ retry.job.attemptCount }}</h2>
      <p>Admin chủ động yêu cầu AI đánh giá lại. Thao tác lưu audit, dùng chung ngân sách provider và có thể gọi tối đa 2 lần xử lý, mỗi lần tối đa 2 HTTP attempts. AI vẫn chỉ đưa gợi ý.</p>
      <Message v-if="retry.error" severity="error" :closable="false">{{ retry.error }}</Message>
      <Message v-if="retry.receipt" severity="success" :closable="false">{{ retry.receipt.alreadyRequested ? 'Yêu cầu đã được ghi nhận trước đó.' : 'Đã lưu audit và đưa công việc vào hàng đợi.' }} Audit #{{ retry.receipt.audit.id }}. Làm mới hàng đợi để xem kết quả phân tích thật.</Message>
      <form v-else-if="canRetry" class="retry-form" @submit.prevent="retry.submit()">
        <label for="retry-reason">Lý do</label><Select input-id="retry-reason" v-model="retry.reason" :options="reasons" option-label="label" option-value="value" :disabled="retry.sending" />
        <div class="retry-consent"><Checkbox input-id="retry-confirm" v-model="retry.confirmed" binary :disabled="retry.sending" /><label for="retry-confirm">Tôi xác nhận yêu cầu phân tích lại phiên bản này. Giới hạn 3 yêu cầu/Admin/giờ, chờ ít nhất 30 giây giữa các yêu cầu cùng công việc.</label></div>
        <Button type="submit" label="Xác nhận yêu cầu phân tích lại" icon="pi pi-refresh" :disabled="!retry.confirmed || retry.sending" :loading="retry.sending" />
      </form>
      <Message v-else-if="!retry.receipt" severity="info" :closable="false">Công việc đang chạy, đã bị thay thế hoặc provider chưa sẵn sàng. Chỉ xem audit; tải hàng đợi mới nhất trước khi thao tác.</Message>
      <h3>Lịch sử yêu cầu của Admin</h3>
      <Button label="Tải audit" text icon="pi pi-refresh" :loading="retry.auditLoading" @click="retry.loadAudit()" />
      <Skeleton v-if="retry.auditLoading" height="5rem" />
      <template v-else-if="retry.audit">
        <DataTable :value="retry.audit.content" data-key="id" size="small" :table-style="{ minWidth: '36rem' }" aria-label="Audit yêu cầu phân tích lại">
          <template #empty>Chưa có yêu cầu phân tích lại được ghi nhận cho công việc này.</template>
          <Column field="id" header="Audit" /><Column header="Người yêu cầu"><template #body="{ data }">Admin #{{ data.requestedById }}</template></Column>
          <Column header="Lý do"><template #body="{ data }">{{ data.reasonCode === 'RETRY_FAILURE' ? 'Thử lại sau lỗi' : 'Đánh giá lại' }}</template></Column>
          <Column field="attemptBaseline" header="Lần trước yêu cầu" /><Column header="Thời điểm"><template #body="{ data }">{{ contentDate(data.requestedAt) }}</template></Column>
        </DataTable>
        <Paginator :first="retry.audit.number * retry.audit.size" :rows="retry.audit.size" :total-records="retry.audit.totalElements" @page="retry.loadAudit($event.page)" />
      </template>
    </div>
    <template #footer><Button label="Đóng và tải hàng đợi" outlined @click="close" /></template>
  </Dialog>
</template>
<script setup lang="ts">
import { computed, onBeforeUnmount } from 'vue'
import Button from 'primevue/button'
import Checkbox from 'primevue/checkbox'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Dialog from 'primevue/dialog'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import { contentDate } from '@/shared/utils/content-format'
import { useModeration } from '../../application/use-moderation'
import { useModerationRetry } from '../../application/use-moderation-retry'
const retry = useModerationRetry(), center = useModeration()
const canRetry = computed(() => center.status?.retrySupported && center.status.enabled && center.status.keyConfigured && retry.job && ['FAILED', 'COMPLETED'].includes(retry.job.jobStatus))
const reasons = computed(() => retry.job?.jobStatus === 'FAILED' ? [{ label: 'Thử lại sau lỗi', value: 'RETRY_FAILURE' }, { label: 'Admin đánh giá lại', value: 'REVIEW_AGAIN' }] : [{ label: 'Admin đánh giá lại', value: 'REVIEW_AGAIN' }])
function close() { retry.close(); center.load() }
onBeforeUnmount(() => retry.close())
</script>
<style scoped>
.retry-panel, .retry-form { display: grid; gap: 16px; }
.retry-panel p, .retry-consent { font-size: 13px; line-height: 1.7; }
.retry-panel h2 { font-size: 17px; }.retry-panel h3 { font-size: 14px; }
.retry-consent { display: flex; gap: 10px; align-items: flex-start; }
</style>
