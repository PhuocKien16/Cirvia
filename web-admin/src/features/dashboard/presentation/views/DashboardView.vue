<template>
  <section class="admin-page" aria-labelledby="dashboard-title">
    <PageHeader title="Tổng quan" title-id="dashboard-title" subtitle="Theo dõi hoạt động và kiểm duyệt cộng đồng Cirvia"><template #actions><span v-if="state.loadedAt" class="last-updated"><i class="pi pi-check-circle" aria-hidden="true" />{{ state.loadedAt.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' }) }}</span><Button label="Làm mới" icon="pi pi-refresh" outlined severity="secondary" :loading="state.loading || activity.loading" @click="refreshDashboard" /></template></PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="refreshDashboard" />
    <div class="metric-grid" :aria-busy="state.loading">
      <MetricCard label="Tổng người dùng" :value="state.counts.users" icon="pi-users" :loading="state.loading" tone="blue" :note="state.users ? `${state.users.active.toLocaleString('vi-VN')} đang hoạt động` : 'Toàn bộ người dùng và quản trị viên'" />
      <MetricCard label="Tổng bài viết" :value="state.counts.posts" icon="pi-file" :loading="state.loading" tone="green" note="Toàn bộ trạng thái bài viết" />
      <MetricCard label="Tổng bình luận" :value="state.counts.comments" icon="pi-comments" :loading="state.loading" tone="slate" note="Bao gồm bình luận và trả lời" />
      <MetricCard label="Báo cáo chờ xử lý" :value="state.counts.pending" icon="pi-flag" :loading="state.loading" tone="amber" note="Cần quản trị viên xem xét" />
    </div>
    <div class="dashboard-primary">
      <ActivityChart :selection="activity.selection" :data="activity.data" :loading="activity.loading" :error="activity.error"
        @mode="activity.selectMode" @period="activity.setPeriod" @retry="activity.load" />
      <ReportStatusChart :statistics="state.reports" :loading="state.loading" :error="state.errors.reports" />
    </div>
    <div class="dashboard-secondary">
      <ReportTargetChart :counts="state.reportTypes" :loading="state.loading" :error="state.errors.recent" />
      <article class="surface recent-reports-card" aria-labelledby="recent-reports-title" :aria-busy="state.loading">
        <header class="card-heading"><div><h2 id="recent-reports-title">Báo cáo gần đây</h2><p>Cập nhật từ cộng đồng</p></div><Button label="Xem tất cả" icon="pi pi-arrow-right" icon-pos="right" text size="small" @click="router.push('/reports')" /></header>
        <div v-if="state.loading" class="recent-skeleton" role="status" aria-label="Đang tải báo cáo gần đây"><Skeleton v-for="item in 3" :key="item" height="3rem" /></div>
        <ChartState v-else-if="!state.recentLoaded" icon="pi-exclamation-circle" title="Chưa tải được báo cáo" :description="state.errors.recent || 'Hãy làm mới để thử lại.'" />
        <ChartState v-else-if="!state.recent.length" icon="pi-inbox" title="Chưa có báo cáo mới" description="Báo cáo từ cộng đồng sẽ xuất hiện tại đây." />
        <ul v-else class="recent-report-list"><li v-for="report in state.recent" :key="report.id"><button class="recent-report" @click="openReport(report.id)"><span class="recent-report-icon"><i :class="['pi', report.targetType === 'POST' ? 'pi-file' : 'pi-comments']" aria-hidden="true" /></span><span class="recent-report-copy"><strong>{{ report.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ report.targetId ?? '—' }}<span class="recent-report-id"> · Báo cáo #{{ report.id }}</span></strong><span>{{ reportReasonLabel(report.reason) }}</span><time>{{ contentDate(report.createdAt) }}</time></span><ReportStateTag :state="report.state" /><i class="pi pi-angle-right recent-report-arrow" aria-hidden="true" /></button></li></ul>
      </article>
    </div>
  </section>
</template>
<script setup lang="ts">
import { onMounted } from 'vue'
import { useRouter } from 'vue-router'
import Button from 'primevue/button'
import Skeleton from 'primevue/skeleton'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import { contentDate } from '@/shared/utils/content-format'
import { reportReasonLabel } from '@/features/reports/domain/report'
import { useReportReview } from '@/features/reports/application/use-report-review'
import ReportStateTag from '@/features/reports/presentation/components/ReportStateTag.vue'
import { useDashboard } from '../../application/use-dashboard'
import ChartState from '../components/ChartState.vue'
import ReportStatusChart from '../components/ReportStatusChart.vue'
import ReportTargetChart from '../components/ReportTargetChart.vue'
import ActivityChart from '../components/ActivityChart.vue'
import { useDashboardActivity } from '../../application/use-dashboard-activity'
const router = useRouter(), state = useDashboard(), review = useReportReview(), activity = useDashboardActivity()
async function refreshDashboard() { await Promise.allSettled([state.load(), activity.load()]) }
async function openReport(id: number) { await router.push('/reports'); if (router.currentRoute.value.name === 'reports') review.open(id) }
onMounted(refreshDashboard)
</script>
<style scoped>
.last-updated { display: flex; align-items: center; gap: 6px; color: var(--text-muted); font-size: 12px; }
.last-updated .pi { color: var(--success-ink); font-size: 12px; }
.dashboard-primary { display: grid; grid-template-columns: minmax(0, 1.65fr) minmax(320px, 1fr); gap: 20px; }
.dashboard-secondary { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 20px; }
.chart-card, .recent-reports-card { overflow: hidden; }
.activity-chart { display: flex; flex-direction: column; }
.activity-chart :deep(.chart-state) { flex: 1; }
.period-filter { display: flex; gap: 4px; padding: 4px; background: var(--bg-color); border: 1px solid var(--border-color); border-radius: var(--radius-sm); flex-shrink: 0; }
.period-filter :deep(.p-button) { padding: 5px 10px; font-size: 12px; border: 0; color: var(--text-muted); font-weight: 400; opacity: .7; }
.period-filter :deep(.period-selected) { background: var(--surface-color); box-shadow: var(--card-shadow); }
.activity-legend { display: flex; gap: 24px; justify-content: center; padding: 0 20px 20px; color: var(--text-muted); font-size: 12px; }
.activity-legend > span { display: flex; align-items: center; gap: 6px; }
.legend-dot { width: 6px; height: 6px; display: inline-block; border-radius: 50%; }
.legend-posts { background: var(--primary-color); }
.legend-comments { background: var(--success-color); }
.legend-users { background: var(--sidebar-muted); }
.recent-report-list { list-style: none; padding: 4px 24px; }
.recent-report-list li + li { border-top: 1px solid var(--border-color); }
.recent-report { display: flex; align-items: center; gap: 12px; width: 100%; padding: 18px 0; background: none; border: 0; text-align: left; color: inherit; }
.recent-report:hover .recent-report-copy strong { color: var(--primary-color); }
.recent-report-icon { display: grid; place-items: center; flex-shrink: 0; width: 36px; height: 40px; border-radius: var(--radius-sm); background: var(--primary-soft); color: var(--primary-color); font-size: 15px; }
.recent-report-copy { display: grid; gap: 4px; min-width: 0; flex: 1; }
.recent-report-copy strong { font-size: 12px; font-weight: 600; }
.recent-report-copy > span { font-size: 12px; color: var(--text-muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.recent-report-copy time { font-size: 12px; color: var(--text-muted); }
.recent-report-id { font-weight: 400; color: var(--text-muted); font-size: 12px; }
.recent-report-arrow { font-size: 12px; color: var(--sidebar-muted); }
.recent-skeleton { padding: 24px; display: grid; gap: 16px; }
@media (max-width: 1199px) { .dashboard-primary { grid-template-columns: minmax(0, 1fr); } }
@media (max-width: 767px) { .dashboard-secondary { grid-template-columns: minmax(0, 1fr); } .last-updated { display: none; } .activity-chart .card-heading { align-items: start; flex-direction: column; gap: 12px; } .activity-legend { gap: 16px; } .recent-report-id { display: none; } }
</style>
