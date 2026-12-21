<template>
  <section class="admin-page" aria-labelledby="reports-title">
    <PageHeader title="Báo cáo vi phạm" title-id="reports-title" subtitle="Tiếp nhận, xem xét và xử lý báo cáo từ cộng đồng."><template #actions><Button label="Làm mới" icon="pi pi-refresh" outlined severity="secondary" :loading="state.loading || state.statsLoading" :disabled="review.mutating" @click="refresh" /></template></PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="refresh" />
    <Message v-if="state.statsError && !state.needsLogin" severity="warn" :closable="false">Chưa tải được thống kê toàn hệ thống. Bạn vẫn có thể xem danh sách bên dưới.</Message>
    <div class="metric-grid report-metrics" :aria-busy="state.statsLoading">
      <MetricCard v-for="metric in metrics" :key="metric.label" :label="metric.label" :value="metric.value" :icon="metric.icon" :tone="metric.tone" :loading="state.statsLoading" note="Toàn hệ thống" />
    </div>

    <div class="surface reports-surface" :aria-busy="state.loading">
      <div class="table-heading"><h2>Hàng đợi kiểm duyệt</h2><span v-if="state.loaded" class="count-chip">{{ state.total.toLocaleString('vi-VN') }} báo cáo</span></div>
      <div class="report-filters">
        <div class="field"><label for="report-state">Trạng thái — toàn hệ thống</label><Select input-id="report-state" :model-value="query.state" :options="reportStates" option-label="label" option-value="value" placeholder="Tất cả trạng thái" :disabled="review.mutating" @update:model-value="changeState" /></div>
        <div class="field"><label for="report-type">Loại — trang hiện tại</label><Select input-id="report-type" :model-value="localType" :options="types" option-label="label" option-value="value" placeholder="Tất cả loại" :disabled="review.mutating" @update:model-value="pageFilter('type', $event)" /></div>
        <div class="field report-reason-filter"><label for="report-reason">Lý do — trang hiện tại</label><Select input-id="report-reason" :model-value="localReason" :options="reasons" option-label="label" option-value="value" placeholder="Tất cả lý do" :disabled="review.mutating" @update:model-value="pageFilter('reason', $event)" /></div>
      </div>
      <p class="report-filter-note">Lọc trạng thái áp dụng toàn bộ báo cáo. Loại và lý do chỉ lọc các dòng của trang đang tải; máy chủ chưa hỗ trợ tìm kiếm toàn hệ thống.</p>
      <p class="result-count" aria-live="polite">{{ state.loaded ? `${state.total.toLocaleString('vi-VN')} báo cáo từ máy chủ · Trang ${query.page + 1} · Hiển thị ${visible.length}/${state.items.length} dòng của trang` : state.loading ? 'Đang tải báo cáo…' : 'Chưa tải được báo cáo' }}</p>
      <div v-if="state.loading" class="loading-rows" role="status" aria-label="Đang tải báo cáo"><Skeleton v-for="index in 4" :key="index" height="4rem" /></div>
      <template v-else-if="state.loaded">
        <DataTable class="reports-table" :value="visible" data-key="id" :row-hover="true" :table-style="{ minWidth: '62rem', width: '100%' }" aria-label="Danh sách báo cáo vi phạm">
          <template #empty><div class="empty-state"><i class="pi pi-inbox" aria-hidden="true" /><h2>{{ state.total ? 'Trang này không có báo cáo phù hợp' : 'Không có báo cáo theo trạng thái đã chọn' }}</h2><p>{{ state.total ? 'Đổi bộ lọc loại/lý do hoặc chuyển trang để xem tiếp.' : 'Chọn trạng thái khác hoặc làm mới danh sách.' }}</p></div></template>
          <Column field="id" header="ID" />
          <Column header="Nội dung bị báo cáo"><template #body="{ data }"><span class="report-target-type">{{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId ?? '—' }}</span><button class="report-excerpt" @click="review.open(data.id)">{{ data.targetSnippet ?? unavailableContent }}</button><small class="report-muted">{{ data.targetAuthorDisplayName || 'Chưa có thông tin tác giả' }}</small></template></Column>
          <Column header="Người gửi"><template #body="{ data }"><div class="report-reporter"><UserAvatar :user="{ displayName: data.reporterDisplayName }" /><span><strong class="report-person">{{ data.reporterDisplayName }}</strong><small class="report-muted">ID {{ data.reporterId }}</small></span></div></template></Column>
          <Column header="Lý do"><template #body="{ data }"><span class="report-reason">{{ reportReasonLabel(data.reason) }}</span></template></Column>
          <Column header="Gửi lúc"><template #body="{ data }"><span class="report-date">{{ contentDate(data.createdAt) }}</span></template></Column>
          <Column header="Trạng thái"><template #body="{ data }"><ReportStateTag :state="data.state" /></template></Column>
          <Column header="Người xử lý"><template #body="{ data }"><span class="report-person">{{ data.reviewedById ? `Quản trị viên #${data.reviewedById}` : 'Chưa xử lý' }}</span></template></Column>
          <Column header="Thao tác" body-class="actions-column"><template #body="{ data }"><RowActions :label="`Thao tác cho báo cáo #${data.id}`" :items="[{ label: 'Chi tiết', icon: 'pi pi-eye', command: () => review.open(data.id) }]" /></template></Column>
        </DataTable>
        <Paginator :first="query.page * query.size" :rows="query.size" :total-records="state.total" :rows-per-page-options="[5, 10, 20, 50]" template="FirstPageLink PrevPageLink PageLinks NextPageLink LastPageLink RowsPerPageDropdown" @page="update({ ...query, page: $event.page, size: $event.rows })" />
      </template>
    </div>
    <ReportDetailDialog />
  </section>
</template>
<script setup lang="ts">
import { computed, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Select from 'primevue/select'
import DataTable from 'primevue/datatable'
import Column from 'primevue/column'
import Paginator from 'primevue/paginator'

import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import RowActions from '@/shared/components/RowActions.vue'
import { contentDate } from '@/shared/utils/content-format'

import { useReports } from '../../application/use-reports'
import { readReportsQuery } from '../../application/report-route'
import { unavailableContent } from '../../application/use-reported-post'
import { useReportReview } from '../../application/use-report-review'
import ReportDetailDialog from '../components/ReportDetailDialog.vue'
import { filterLoadedReports, reportReasonLabel, reportReasons, reportStates, type ReportsQuery, type ReportState, type ReportReason, type ReportTarget } from '../../domain/report'
import ReportStateTag from '../components/ReportStateTag.vue'
const state = useReports(), review = useReportReview(), route = useRoute(), router = useRouter()
const query = computed(() => readReportsQuery(route.query))
const localType = computed(() => ['POST', 'COMMENT'].includes(String(route.query.type)) ? route.query.type as ReportTarget : null)
const localReason = computed(() => reportReasons.some(reason => reason.value === route.query.reason) ? route.query.reason as ReportReason : null)
const visible = computed(() => filterLoadedReports(state.items, localType.value, localReason.value))

const types = [{ label: 'Tất cả loại', value: null }, { label: 'Bài viết', value: 'POST' }, { label: 'Bình luận', value: 'COMMENT' }]
const reasons = [{ label: 'Tất cả lý do', value: null }, ...reportReasons]
const metrics = computed(() => [
  { label: 'Tất cả báo cáo', value: state.statistics?.total, icon: 'pi-flag', tone: 'blue' as const },
  { label: 'Chờ xử lý', value: state.statistics?.PENDING, icon: 'pi-clock', tone: 'amber' as const },
  { label: 'Đã xem xét / giải quyết', value: state.statistics ? state.statistics.REVIEWED + state.statistics.RESOLVED : undefined, icon: 'pi-check-circle', tone: 'green' as const },
  { label: 'Đã bác bỏ', value: state.statistics?.DISMISSED, icon: 'pi-times-circle', tone: 'slate' as const }
])
function update(value: ReportsQuery) { if (review.mutating) return; router.push({ query: { ...route.query, page: value.page || undefined, size: value.size === 10 ? undefined : value.size, state: value.state || undefined } }) }
function changeState(value: ReportState | null) { update({ ...query.value, page: 0, state: value }) }
function pageFilter(key: 'type' | 'reason', value: string | null) { if (review.mutating) return; router.replace({ query: { ...route.query, [key]: value || undefined } }) }
function refresh() { if (review.mutating) return; state.load(query.value, true); state.loadStatistics(true) }

watch(query, value => { state.load(value); state.loadStatistics() }, { immediate: true })
watch([() => state.loaded, () => review.mutating], ([loaded, mutating]) => { if (loaded && !mutating && state.query.page !== query.value.page) update(state.query) })

</script>
<style scoped>
.reports-surface { padding: 24px 24px 0; min-width: 0; }
.report-reporter { display: flex; gap: 10px; align-items: center; }
.report-filters { display: flex; flex-wrap: wrap; gap: 16px; }
.report-filters .field { flex: 1; min-width: 180px; }
.report-reason-filter { max-width: 300px; }
.report-filter-note { color: var(--text-muted); font-size: 12px; line-height: 1.6; margin-top: 14px; }
.reports-table { max-width: 100%; }
.reports-table :deep(.p-datatable-table-container) { overflow-x: auto; }
.report-target-type { display: block; font-size: 12px; color: var(--text-muted); margin-bottom: 5px; }
.report-excerpt { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; border: 0; background: none; color: var(--text-color); text-align: left; cursor: pointer; line-height: 1.6; min-width: 180px; max-width: 300px; overflow-wrap: anywhere; }
.report-muted { display: block; color: var(--text-muted); font-size: 12px; }
.report-person { display: block; min-width: 120px; max-width: 180px; overflow-wrap: anywhere; font-size: 13px; }
.report-date { display: block; min-width: 100px; font-size: 12px; color: var(--text-muted); }
.report-reason { display: block; min-width: 130px; max-width: 180px; }
.report-detail-heading { display: flex; justify-content: space-between; flex-wrap: wrap; gap: 12px; margin-bottom: 22px; }
.report-detail-heading h2 { font-size: 20px; }
.report-text { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.7; }
.reported-content { padding: 18px; border-radius: 10px; background: var(--bg-color); margin-bottom: 22px; }
.reported-content h3, .report-review-heading { font-size: 15px; margin-bottom: 12px; }
.reported-content .report-text { margin: 12px 0 16px; font-size: 14px; }
.report-metrics .metric-value { font-size: 32px; }
@media(max-width: 768px) { .reports-surface { padding: 20px 16px 0; } .report-reason-filter { max-width: none; } }
</style>
