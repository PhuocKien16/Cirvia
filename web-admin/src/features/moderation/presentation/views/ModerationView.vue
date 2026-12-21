<template>
  <section class="admin-page" aria-labelledby="moderation-title">
    <PageHeader title="Trung tâm kiểm duyệt AI" title-id="moderation-title" subtitle="AI hỗ trợ đánh giá; Admin chịu trách nhiệm quyết định.">
      <template #actions><Tag value="Chỉ quan sát" icon="pi pi-eye" severity="info" /><Button label="Làm mới" icon="pi pi-refresh" outlined severity="secondary" :loading="state.loading" @click="state.load()" /></template>
    </PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="state.load()" />
    <Message v-if="state.status && !state.status.enabled" severity="warn" :closable="false">AI Moderation đang tắt trên Backend. Bật CIRVIA_MODERATION_ENABLED và khởi động lại Backend để phân tích nội dung mới. Lịch sử đã lưu vẫn có thể xem bên dưới.</Message>
    <Message v-else-if="state.status && !state.status.keyConfigured" severity="warn" :closable="false">Backend chưa đọc được OPENAI_API_KEY. Cấu hình key ở Backend và khởi động lại để phân tích nội dung mới.</Message>
    <Message v-if="state.status?.pendingInProcess" severity="info" :closable="false">Backend đang xử lý {{ state.status.pendingInProcess }} công việc AI. Làm mới để xem kết quả đã lưu.</Message>
    <Message v-if="state.status?.persistencePending" severity="error" :closable="false">Có {{ state.status.persistencePending }} kết quả AI thật chưa lưu được vào database. Backend đang thử lưu lại cùng kết quả; chưa tính vào KPI đã phân tích. Không khởi động lại Backend khi chưa kiểm tra kết nối DB.</Message>
    <Message v-if="state.status && !state.status.rankingEnabled" severity="info" :closable="false">Thang Risk Score của Cirvia chưa được bật. Cần phê duyệt trọng số và ngưỡng trước khi bật; các kết quả chưa có điểm tổng hợp được giữ trống. Điểm gốc từng nhóm từ OpenAI vẫn được xem trong chi tiết.</Message>
    <div class="moderation-metrics">
      <MetricCard label="Đã phân tích" :value="state.statistics?.completed" icon="pi-shield" tone="blue" :loading="state.loading" :note="scopeNote" />
      <MetricCard label="Cần xem xét" :value="state.statistics?.needsReview" icon="pi-flag" tone="amber" :loading="state.loading" note="Gợi ý REVIEW từ AI, chờ đánh giá của Admin" />
      <MetricCard label="Ưu tiên cao" :value="state.statistics?.highPriority" icon="pi-exclamation-triangle" tone="slate" :loading="state.loading" note="Mức HIGH theo bộ quy tắc của Backend" />
    </div>
    <Message v-if="state.statistics && (state.statistics.failed || state.statistics.unavailable)" severity="warn" :closable="false">Có {{ state.statistics.failed }} lần phân tích lỗi hoặc timeout và {{ state.statistics.unavailable }} lần chưa thể phân tích trong tập kết quả. Lọc trạng thái để xem mã lỗi.</Message>
    <ModerationQueue v-if="state.status?.storageState === 'READY'" />
    <section class="surface moderation-results" :aria-busy="state.loading" aria-labelledby="analysis-list-title">
      <div class="table-heading"><h2 id="analysis-list-title">Lịch sử phân tích</h2><span v-if="state.page" class="count-chip">{{ state.page.totalElements.toLocaleString('vi-VN') }} bản ghi</span></div>
      <form class="moderation-filters" @submit.prevent="apply">
        <div class="field search-field"><label for="ai-query">Tìm theo mã nội dung, mã OpenAI hoặc nhóm vi phạm</label><InputText id="ai-query" v-model="filters.q" maxlength="120" type="search" placeholder="ID, modr-… hoặc category" /></div>
        <div class="field"><label for="ai-type">Loại nội dung</label><Select input-id="ai-type" v-model="filters.targetType" :options="types" option-label="label" option-value="value" placeholder="Tất cả nội dung" /></div>
        <div class="field"><label for="ai-state">Trạng thái AI</label><Select input-id="ai-state" v-model="filters.analysisStatus" :options="statuses" option-label="label" option-value="value" placeholder="Tất cả trạng thái AI" /></div>
        <div class="field"><label for="ai-priority">Mức ưu tiên</label><Select input-id="ai-priority" v-model="filters.priorityLevel" :options="priorities" option-label="label" option-value="value" placeholder="Tất cả mức ưu tiên" /></div>
        <div class="field"><label for="ai-category">Nhóm được phát hiện</label><Select input-id="ai-category" v-model="filters.category" :options="categories" option-label="label" option-value="value" placeholder="Tất cả nhóm vi phạm" /></div>
        <div class="field"><label for="ai-scope">Phạm vi lịch sử</label><Select input-id="ai-scope" v-model="filters.view" :options="scopes" option-label="label" option-value="value" /></div>
        <div class="field"><label for="ai-order">Sắp xếp</label><Select input-id="ai-order" v-model="filters.order" :options="orders" option-label="label" option-value="value" /></div>
        <div class="field"><label for="ai-model">Model (tên đầy đủ)</label><InputText id="ai-model" v-model="filters.model" maxlength="200" placeholder="omni-moderation-latest" /></div>
        <div class="field"><label for="ai-from">Từ (giờ địa phương)</label><InputText id="ai-from" v-model="filters.from" type="datetime-local" /></div>
        <div class="field"><label for="ai-to">Đến, không gồm mốc này</label><InputText id="ai-to" v-model="filters.to" type="datetime-local" /></div>
        <Button type="submit" label="Áp dụng" icon="pi pi-filter" :disabled="state.loading" /><Button label="Xóa bộ lọc" text :disabled="state.loading" @click="reset" />
      </form>
      <p class="result-count" aria-live="polite">{{ state.loading ? 'Đang tải lịch sử AI…' : state.page ? `Trang ${state.params.page + 1} · ${scopeNote}` : 'Chưa tải được lịch sử AI' }}</p>
      <div v-if="state.loading" class="loading-rows" role="status" aria-label="Đang tải lịch sử AI"><Skeleton v-for="i in 4" :key="i" height="4rem" /></div>
      <template v-else-if="state.page">
        <DataTable :value="state.page.content" data-key="id" row-hover class="moderation-table" :table-style="{ minWidth: '70rem' }" aria-label="Kết quả phân tích AI">
          <template #empty><div class="empty-state"><i class="pi pi-shield" aria-hidden="true" /><h2>Chưa có bản phân tích phù hợp</h2><p v-if="state.status?.enabled && state.status.keyConfigured">Tạo hoặc chỉnh sửa bài viết, đăng bình luận mới rồi làm mới trang sau khi Backend xử lý. Bạn cũng có thể thử bộ lọc khác.</p><p v-else>Cấu hình AI trên Backend để phân tích nội dung mới. Kho lịch sử hiện chưa có bản ghi khớp bộ lọc.</p></div></template>
          <Column header="Nội dung"><template #body="{ data }"><div class="analysis-source"><button class="source-title" @click="state.open(data.id)">{{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId }}</button><small>{{ data.authorName || 'Chưa có thông tin tác giả' }}</small><p>{{ data.excerpt ?? sourceMessage(data.sourceState) }}</p><ContentStatus v-if="data.publicationStatus && data.contentAvailable" :value="data.publicationStatus" /><Tag v-if="data.sourceState !== 'CURRENT'" :value="sourceLabel(data.sourceState)" severity="warn" /></div></template></Column>
          <Column header="Trạng thái AI"><template #body="{ data }"><Tag :value="analysisLabel(data.analysisStatus)" :severity="analysisSeverity(data.analysisStatus)" /><small v-if="data.errorCode" class="error-code">{{ providerError(data.errorCode) }}</small><small v-if="data.jobStatus === 'SUPERSEDED'" class="muted">Phiên bản cũ</small></template></Column>
          <Column header="Điểm tổng hợp Cirvia"><template #body="{ data }"><strong>{{ score(data.riskPriorityScore) }}</strong><small v-if="data.analysisStatus === 'COMPLETED' && data.riskPriorityScore === null" class="muted">Chưa được hiệu chỉnh</small></template></Column>
          <Column header="Mức ưu tiên (Risk Level)"><template #body="{ data }"><Tag v-if="data.priorityLevel" :value="priorityLabel(data.priorityLevel)" :severity="prioritySeverity(data.priorityLevel)" /><span v-else>—</span></template></Column>
          <Column header="Nhóm AI phát hiện"><template #body="{ data }"><div class="category-tags"><Tag v-for="category in data.detectedCategories" :key="category" :value="categoryLabel(category)" :title="category" severity="secondary" /><span v-if="!data.detectedCategories.length" class="muted">{{ data.analysisStatus === 'COMPLETED' ? 'Không có cờ vi phạm' : 'Chưa có kết quả' }}</span></div></template></Column>
          <Column header="Gợi ý AI"><template #body="{ data }">{{ actionLabel(data.recommendedAction) }}</template></Column>
          <Column header="Model / thời gian"><template #body="{ data }"><small>{{ data.model ?? 'Chưa có model trả kết quả' }}</small><small>{{ contentDate(data.evaluatedAt) }}</small><small v-if="data.analysisAttempt">Lần xử lý #{{ data.analysisAttempt }}</small></template></Column>
          <Column header="Chi tiết"><template #body="{ data }"><Button label="Xem" icon="pi pi-eye" text size="small" :aria-label="`Xem phân tích AI ${data.id}`" @click="state.open(data.id)" /></template></Column>
        </DataTable>
        <Paginator :first="state.params.page * state.params.size" :rows="state.params.size" :total-records="state.page.totalElements" :rows-per-page-options="[5, 10, 20, 50]" @page="state.load({ ...state.params, page: $event.page, size: $event.rows })" />
      </template>
    </section>
    <section v-if="state.statistics?.totalRecords" class="surface moderation-summary" aria-label="Thống kê trạng thái phân tích">
      <h2>Trạng thái xử lý AI</h2><div v-for="bucket in buckets" :key="bucket.label" class="summary-row"><span>{{ bucket.label }}</span><div class="summary-track"><span :style="{ width: `${100 * bucket.count / state.statistics.totalRecords}%` }" /></div><strong>{{ bucket.count.toLocaleString('vi-VN') }}</strong></div>
      <p class="muted">Thống kê toàn bộ tập kết quả theo bộ lọc · {{ contentDate(state.statistics.asOf) }}</p>
    </section>
    <nav class="moderation-navigation" aria-label="Công cụ kiểm duyệt hiện có"><RouterLink to="/reports"><i class="pi pi-flag" aria-hidden="true" />Báo cáo vi phạm</RouterLink><RouterLink to="/posts">Quản lý bài viết</RouterLink><RouterLink to="/comments">Quản lý bình luận</RouterLink></nav>
    <ModerationTestLab v-if="state.status && !state.needsLogin" />
    <Dialog :visible="state.detailId !== null" modal header="Chi tiết phân tích AI" :style="{ width: '58rem' }" :breakpoints="{ '960px': '94vw' }" @update:visible="state.close">
      <div v-if="state.detailLoading" class="loading-rows" role="status" aria-label="Đang tải chi tiết AI"><Skeleton height="4rem" /><Skeleton height="10rem" /></div>
      <AdminLoadError v-else-if="state.detailError" :message="state.detailError" :needs-login="state.needsLogin" @retry="state.detailId && state.open(state.detailId)" />
      <div v-else-if="state.detail" class="analysis-detail">
        <div class="detail-tags"><Tag :value="analysisLabel(state.detail.analysis.analysisStatus)" :severity="analysisSeverity(state.detail.analysis.analysisStatus)" /><Tag value="Chỉ quan sát" severity="info" /><ContentStatus v-if="state.detail.analysis.publicationStatus && state.detail.analysis.contentAvailable" :value="state.detail.analysis.publicationStatus" /><Tag :value="sourceLabel(state.detail.analysis.sourceState)" :severity="state.detail.analysis.sourceCurrent ? 'secondary' : 'warn'" /></div>
        <h2>{{ state.detail.analysis.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ state.detail.analysis.targetId }}</h2>
        <Message v-if="state.detail.analysis.errorCode" severity="warn" :closable="false">{{ providerError(state.detail.analysis.errorCode) }} · {{ state.detail.analysis.errorCode }}</Message>
        <p v-if="state.detail.contentText !== null" class="source-text">{{ state.detail.contentText }}</p><Message v-else severity="info" :closable="false">{{ sourceMessage(state.detail.analysis.sourceState) }}</Message>
        <dl class="analysis-facts"><div><dt>Gợi ý AI</dt><dd>{{ actionLabel(state.detail.analysis.recommendedAction) }}</dd></div><div><dt>Mức ưu tiên (Risk Level)</dt><dd>{{ priorityLabel(state.detail.analysis.priorityLevel) }}</dd></div><div><dt>Risk Score Cirvia (0–100)</dt><dd>{{ score(state.detail.analysis.riskPriorityScore) }}</dd></div><div><dt>Model trả kết quả</dt><dd>{{ state.detail.analysis.model ?? 'Chưa có phản hồi hợp lệ' }}</dd></div><div><dt>Bộ quy tắc</dt><dd>{{ state.detail.analysis.ruleVersion }}</dd></div><div><dt>Thời gian phân tích</dt><dd>{{ contentDate(state.detail.analysis.evaluatedAt) }}</dd></div><div><dt>Mã yêu cầu OpenAI</dt><dd>{{ state.detail.providerRequestId ?? '—' }}</dd></div><div><dt>HTTP attempts được adapter xác nhận</dt><dd>{{ state.detail.analysis.errorCode === 'PROVIDER_FAILURE' ? 'Chưa xác nhận' : state.detail.providerAttempts }}</dd></div></dl>
        <p v-if="state.detail.analysis.analysisStatus === 'COMPLETED' && state.detail.analysis.riskPriorityScore === null" class="muted">Điểm tổng hợp Cirvia đang chờ cấu hình thang điểm được duyệt. Mức ưu tiên hiện dựa trên cờ vi phạm của bộ quy tắc Backend; điểm gốc OpenAI bên dưới được giữ riêng.</p>
        <p class="muted">Điểm gốc 0–1 là tín hiệu model, không phải xác suất vi phạm đã kiểm chứng hay độ chính xác đo được. Lần xử lý {{ state.detail.analysis.analysisAttempt ?? 'chưa được Backend cung cấp' }}; gợi ý AI không phải quyết định xử lý của Admin.</p>
        <DataTable v-if="categoryRows.length" :value="categoryRows" data-key="name" size="small" aria-label="Điểm gốc và cờ từng nhóm AI"><Column header="Nhóm vi phạm"><template #body="{ data }"><strong>{{ categoryLabel(data.name) }}</strong><small class="category-code">{{ data.name }}</small></template></Column><Column header="Cờ vi phạm"><template #body="{ data }">{{ data.flag === null ? 'Chưa xác định' : data.flag ? 'Có' : 'Không' }}</template></Column><Column header="Điểm gốc OpenAI (0–1)"><template #body="{ data }"><span :title="String(data.score)">{{ probability(data.score) }}</span></template></Column><Column header="Loại dữ liệu"><template #body="{ data }">{{ data.types.join(', ') }}</template></Column></DataTable>
        <div><h3>Lý do đánh giá</h3><div class="category-tags"><Tag v-for="reason in state.detail.reasonCodes" :key="reason" :value="reasonLabel(reason)" :title="reason" severity="secondary" /></div></div>
        <details><summary>Phiên bản nội dung và mã kỹ thuật</summary><p class="fingerprint">{{ state.detail.contentFingerprint }}</p><small>{{ state.detail.configuredModel }} · {{ state.detail.redactionVersion }}</small><ul><li v-for="reason in state.detail.reasonCodes" :key="reason">{{ reason }}</li></ul></details>
        <details v-if="categoryRows.length"><summary>JSON điểm gốc OpenAI</summary><pre class="raw-scores">{{ JSON.stringify(state.detail.categoryScores, null, 2) }}</pre></details>
        <p class="muted">Kết quả AI là gợi ý. Admin thực hiện đánh giá và thao tác bằng các công cụ quản lý nội dung hiện có.</p>
      </div>
      <template #footer><Button label="Đóng" outlined severity="secondary" @click="state.close" /><Button v-if="state.detail?.analysis.postId && state.detail.analysis.contentAvailable" :label="state.detail.analysis.sourceCurrent ? 'Xem bài viết' : 'Xem bài viết hiện tại'" icon="pi pi-external-link" outlined @click="openPost" /><Button v-if="state.detail?.analysis.contentAvailable" label="Quản lý nội dung" icon="pi pi-arrow-right" @click="manageSource" /></template>
    </Dialog>
    <PostDetailDialog />
  </section>
</template>
<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, watch } from 'vue'
import { RouterLink, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Dialog from 'primevue/dialog'
import InputText from 'primevue/inputtext'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import { contentDate } from '@/shared/utils/content-format'
import { usePostDetail } from '@/features/posts/application/use-post-detail'
import PostDetailDialog from '@/features/posts/presentation/components/PostDetailDialog.vue'
import ModerationQueue from '../components/ModerationQueue.vue'
import ModerationTestLab from '../components/ModerationTestLab.vue'
import { useModeration } from '../../application/use-moderation'
import { initialModerationQuery } from '../../domain/moderation'
import { actionLabel, analysisLabel, analysisSeverity, priorityLabel, prioritySeverity, providerError, score, probability, categoryLabel, sourceLabel, sourceMessage, reasonLabel, types, statuses, priorities, categories, scopes, orders } from '../moderation-format'
const state = useModeration(), router = useRouter(), post = usePostDetail(), filters = reactive(initialModerationQuery())
const scopeNote = computed(() => state.params.view === 'current' ? 'Kết quả mới nhất theo nội dung và bộ lọc' : 'Mọi lần phân tích đã lưu theo bộ lọc')
const categoryRows = computed(() => state.detail ? Object.entries(state.detail.categoryFlags).map(([name, flag]) => ({ name, flag, score: state.detail!.categoryScores[name], types: state.detail!.categoryAppliedInputTypes[name] ?? [] })) : [])
const buckets = computed(() => [{ label: 'Hoàn tất', count: state.statistics?.completed ?? 0 }, { label: 'Lỗi / timeout', count: state.statistics?.failed ?? 0 }, { label: 'Chưa thể phân tích', count: state.statistics?.unavailable ?? 0 }])
watch(() => state.params, value => Object.assign(filters, value))
function apply() { state.load({ ...filters, q: filters.q.trim(), page: 0, size: state.params.size }) }
function reset() { state.load(initialModerationQuery()) }
function openPost() { const id = state.detail?.analysis.postId; if (id) { state.close(); post.open(id) } }
function manageSource() { const row = state.detail?.analysis; if (!row) return; state.close(); router.push(row.targetType === 'COMMENT' ? { name: 'comments', query: { postId: row.postId } } : { name: 'posts' }) }
onMounted(() => state.load())
onBeforeUnmount(() => { state.clear(); post.close() })
</script>
<style scoped>
.moderation-metrics { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 20px; }
.moderation-results { padding: 24px 24px 0; min-width: 0; }
.moderation-filters { display: flex; align-items: end; flex-wrap: wrap; gap: 14px; }
.moderation-filters .field { min-width: 165px; }
.moderation-filters .p-select { width: 100%; max-width: 280px; }
.moderation-filters .search-field { min-width: 250px; flex: 1 1 380px; }
.moderation-table :deep(.p-datatable-table-container) { overflow-x: auto; }
.analysis-source { min-width: 200px; max-width: 300px; display: grid; justify-items: start; gap: 7px; }
.source-title { background: none; border: 0; padding: 4px 0; color: var(--primary-color); font-weight: 600; cursor: pointer; text-align: left; }
.source-title:hover { text-decoration: underline; }
.analysis-source p { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; font-size: 13px; overflow-wrap: anywhere; }
.muted, .analysis-source small { color: var(--text-muted); font-size: 12px; }
td .muted, .error-code { display: block; margin-top: 6px; max-width: 180px; }
.category-tags, .detail-tags { display: flex; gap: 6px; flex-wrap: wrap; }
.category-tags { max-width: 360px; }
.category-tags :deep(.p-tag) { overflow-wrap: anywhere; white-space: normal; }
.moderation-navigation { display: flex; gap: 24px; flex-wrap: wrap; padding: 0 4px; }
.moderation-navigation a { display: inline-flex; align-items: center; gap: 8px; min-height: 44px; font-weight: 600; }
.moderation-summary { padding: 24px; display: grid; gap: 16px; }
.summary-row { display: grid; grid-template-columns: 150px 1fr 70px; align-items: center; gap: 12px; font-size: 13px; }
.summary-track { height: 8px; background: var(--surface-ground); border-radius: 8px; overflow: hidden; }
.summary-track span { display: block; height: 100%; background: var(--primary-color); border-radius: inherit; }
.summary-row strong { text-align: right; }
.analysis-detail { display: grid; gap: 20px; min-width: 0; }
.analysis-detail h2 { font-size: 18px; }
.analysis-detail h3 { font-size: 14px; margin-bottom: 12px; }
.source-text { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.7; max-height: 260px; overflow-y: auto; }
.analysis-facts { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 18px; margin: 0; }
.analysis-facts dt { color: var(--text-muted); font-size: 12px; margin-bottom: 6px; }
.analysis-facts dd { margin: 0; overflow-wrap: anywhere; font-size: 13px; }
.fingerprint { overflow-wrap: anywhere; font-family: monospace; padding: 12px 0; }
.category-code { display: block; margin-top: 4px; color: var(--text-muted); font-size: 12px; overflow-wrap: anywhere; }
.raw-scores { white-space: pre-wrap; overflow-wrap: anywhere; font-size: 12px; margin-top: 12px; }
@media (max-width: 767px) { .moderation-metrics { grid-template-columns: 1fr; gap: 12px; } .moderation-results { padding: 20px 16px 0; } .moderation-filters .field { min-width: 0; width: 100%; } .moderation-filters .p-select { max-width: none; } .analysis-facts { grid-template-columns: 1fr; } .summary-row { grid-template-columns: 115px 1fr 48px; gap: 6px; } }
</style>
