<template>
  <section class="admin-page" aria-labelledby="dashboard-title">
    <PageHeader
      eyebrow="Tổng quan hệ thống"
      title="Bảng điều khiển cộng đồng"
      title-id="dashboard-title"
      subtitle="Giám sát chỉ số vận hành thực tế, xu hướng nội dung và khối lượng công việc kiểm duyệt cần xử lý."
    >
      <template #actions>
        <span v-if="state.loadedAt" class="last-updated" role="status">
          <AdminIcon name="check" :size="15" />
          <span>Cập nhật {{ state.loadedAt.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit', second: '2-digit' }) }}</span>
        </span>
        <Button
          label="Làm mới"
          outlined
          severity="secondary"
          :loading="state.loading || activity.loading"
          @click="refreshDashboard"
        >
          <template #icon>
            <AdminIcon name="refresh" :size="15" />
          </template>
        </Button>
      </template>
    </PageHeader>

    <AdminLoadError
      v-if="state.error"
      :message="state.error"
      :needs-login="state.needsLogin"
      @retry="refreshDashboard"
    />

    <!-- 1. Primary Navigable KPI Cards -->
    <div class="metric-grid" :aria-busy="state.loading">
      <MetricCard
        label="Tổng người dùng"
        :value="state.counts.users"
        icon="users"
        :loading="state.loading"
        tone="blue"
        to="/users"
        :note="
          state.users
            ? `${state.users.active.toLocaleString('vi-VN')} hoạt động · ${state.users.suspended.toLocaleString('vi-VN')} bị khóa`
            : 'Quản lý danh sách tài khoản'
        "
      />
      <MetricCard
        label="Tổng bài viết"
        :value="state.counts.posts"
        icon="posts"
        :loading="state.loading"
        tone="green"
        to="/posts"
        note="Tra cứu & kiểm soát bài viết"
      />
      <MetricCard
        label="Tổng bình luận"
        :value="state.counts.comments"
        icon="comments"
        :loading="state.loading"
        tone="slate"
        to="/comments"
        note="Bao gồm bình luận gốc và phản hồi"
      />
      <MetricCard
        label="Báo cáo chờ xử lý"
        :value="state.counts.pending"
        icon="reports"
        :loading="state.loading"
        tone="amber"
        :to="{ path: '/reports', query: { state: 'PENDING' } }"
        note="Mở danh sách báo cáo chờ duyệt"
      />
    </div>

    <!-- 2. Pending Administration Tasks (Công việc cần xử lý) -->
    <section class="surface pending-center" aria-labelledby="pending-work-title">
      <header class="card-heading">
        <div>
          <h2 id="pending-work-title">Công việc cần xử lý</h2>
          <p>Truy cập nhanh các hàng đợi đang chờ quản trị viên quyết định</p>
        </div>
        <span class="soft-badge">
          <AdminIcon name="activity" :size="14" />
          <span>Số liệu thời gian thực</span>
        </span>
      </header>

      <div class="pending-grid">
        <router-link
          class="pending-item"
          :class="{ 'has-urgent': (state.counts.pending ?? 0) > 0 }"
          :to="{ path: '/reports', query: { state: 'PENDING' } }"
        >
          <span class="pending-icon tone-amber">
            <AdminIcon name="reports" :size="18" />
          </span>
          <div class="pending-copy">
            <strong>Báo cáo vi phạm chờ xử lý</strong>
            <span>Báo cáo từ thành viên chưa được đánh giá</span>
          </div>
          <strong class="pending-count">{{ formatCount(state.counts.pending) }}</strong>
          <AdminIcon name="arrow-right" :size="15" />
        </router-link>

        <router-link
          class="pending-item"
          :class="{ 'has-urgent': (state.pendingWork.needsReview ?? 0) > 0 }"
          :to="{ path: '/moderation', query: { tab: 'history', recommendedAction: 'REVIEW' } }"
        >
          <span class="pending-icon tone-blue">
            <AdminIcon name="moderation" :size="18" />
          </span>
          <div class="pending-copy">
            <strong>Nội dung AI đề xuất xem xét</strong>
            <span>AI đánh dấu cần quản trị viên kiểm chứng</span>
          </div>
          <strong class="pending-count">{{ formatCount(state.pendingWork.needsReview) }}</strong>
          <AdminIcon name="arrow-right" :size="15" />
        </router-link>

        <router-link
          class="pending-item"
          :class="{ 'has-urgent': (state.pendingWork.pendingAppeals ?? 0) > 0 }"
          :to="{ path: '/appeals', query: { status: 'SUBMITTED' } }"
        >
          <span class="pending-icon tone-green">
            <AdminIcon name="appeals" :size="18" />
          </span>
          <div class="pending-copy">
            <strong>Khiếu nại chờ xử lý</strong>
            <span>Yêu cầu xem xét lại quyết định ẩn nội dung</span>
          </div>
          <strong class="pending-count">{{ formatCount(state.pendingWork.pendingAppeals) }}</strong>
          <AdminIcon name="arrow-right" :size="15" />
        </router-link>

        <router-link
          class="pending-item"
          :class="{ 'has-urgent': (state.pendingWork.failedJobs ?? 0) > 0 }"
          :to="{ path: '/moderation', query: { tab: 'queue', jobStatus: 'FAILED' } }"
        >
          <span class="pending-icon tone-red">
            <AdminIcon name="warning" :size="18" />
          </span>
          <div class="pending-copy">
            <strong>Lỗi phân tích AI</strong>
            <span>Công việc kiểm duyệt gặp lỗi cần chạy lại</span>
          </div>
          <strong class="pending-count">{{ formatCount(state.pendingWork.failedJobs) }}</strong>
          <AdminIcon name="arrow-right" :size="15" />
        </router-link>
      </div>
    </section>

    <!-- 3. Community Activity Chart & Report Status Distribution -->
    <div class="dashboard-primary">
      <ActivityChart
        :selection="activity.selection"
        :data="activity.data"
        :loading="activity.loading"
        :error="activity.error"
        @mode="activity.selectMode"
        @period="activity.setPeriod"
        @retry="activity.load"
      />
      <ReportStatusChart
        :statistics="state.reports"
        :loading="state.loading"
        :error="state.errors.reports"
      />
    </div>

    <!-- 4. Report Target Distribution & Recent Reports -->
    <div class="dashboard-secondary">
      <ReportTargetChart
        :counts="state.reportTypes"
        :loading="state.loading"
        :error="state.errors.reports || state.errors.recent"
      />

      <article
        class="surface recent-reports-card"
        aria-labelledby="recent-reports-title"
        :aria-busy="state.loading"
      >
        <header class="card-heading">
          <div>
            <h2 id="recent-reports-title">Báo cáo gần đây</h2>
            <p>Các báo cáo mới nhất được gửi từ cộng đồng</p>
          </div>
          <Button
            label="Xem tất cả"
            text
            size="small"
            @click="router.push('/reports')"
          >
            <template #icon>
              <AdminIcon name="arrow-right" :size="14" />
            </template>
          </Button>
        </header>

        <div
          v-if="state.loading"
          class="recent-skeleton"
          role="status"
          aria-label="Đang tải báo cáo gần đây"
        >
          <Skeleton v-for="item in 4" :key="item" height="3.2rem" />
        </div>
        <AdminEmptyState
          v-else-if="!state.recentLoaded"
          icon="alert"
          title="Chưa tải được báo cáo gần đây"
          :description="state.errors.recent || 'Hãy làm mới để thử lại.'"
        />
        <AdminEmptyState
          v-else-if="!state.recent.length"
          icon="check"
          title="Chưa có báo cáo mới"
          description="Các báo cáo vi phạm từ cộng đồng sẽ hiển thị tại đây."
        />
        <ul v-else class="recent-report-list">
          <li v-for="report in state.recent" :key="report.id">
            <button type="button" class="recent-report" @click="openReport(report.id)">
              <span class="recent-report-icon">
                <AdminIcon :name="report.targetType === 'POST' ? 'posts' : 'comments'" :size="17" />
              </span>
              <span class="recent-report-copy">
                <strong>
                  {{ report.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ report.targetId ?? '—' }}
                  <span class="recent-report-id"> · Báo cáo #{{ report.id }}</span>
                </strong>
                <span>
                  {{ reportReasonLabel(report.reason) }} · Gửi bởi {{ report.reporterDisplayName }}
                </span>
                <time>{{ contentDate(report.createdAt) }}</time>
              </span>
              <ReportStateTag :state="report.state" />
              <AdminIcon name="chevron-right" :size="15" />
            </button>
          </li>
        </ul>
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
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import { contentDate } from '@/shared/utils/content-format'
import { reportReasonLabel } from '@/features/reports/domain/report'
import { useReportReview } from '@/features/reports/application/use-report-review'
import ReportStateTag from '@/features/reports/presentation/components/ReportStateTag.vue'
import { useDashboard } from '../../application/use-dashboard'
import ReportStatusChart from '../components/ReportStatusChart.vue'
import ReportTargetChart from '../components/ReportTargetChart.vue'
import ActivityChart from '../components/ActivityChart.vue'
import { useDashboardActivity } from '../../application/use-dashboard-activity'

const router = useRouter()
const state = useDashboard()
const review = useReportReview()
const activity = useDashboardActivity()

function formatCount(value: number | null | undefined): string {
  if (value === null || value === undefined) return '—'
  return value.toLocaleString('vi-VN')
}

async function refreshDashboard() {
  await Promise.allSettled([state.load(), activity.load()])
}

async function openReport(id: number) {
  await router.push('/reports')
  if (router.currentRoute.value.name === 'reports') {
    review.open(id)
  }
}

onMounted(refreshDashboard)
</script>

<style scoped>
.last-updated {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--success-ink);
  background: var(--success-soft);
  padding: 6px 12px;
  border-radius: 999px;
  font-size: 12px;
  font-weight: 600;
}
.pending-center { overflow: hidden; }
.pending-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 12px;
  padding: 18px 22px 22px;
}
.pending-item {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 14px 16px;
  border-radius: var(--radius-md);
  border: 1px solid var(--border-color);
  background: var(--surface-subtle);
  color: var(--text-color);
  transition: border-color 0.14s ease, background-color 0.14s ease, transform 0.14s ease;
}
.pending-item:hover {
  border-color: var(--primary-border);
  background: var(--surface-color);
  transform: translateY(-1px);
}
.pending-item.has-urgent {
  border-color: color-mix(in srgb, var(--primary-color) 26%, var(--border-color));
}
.pending-icon {
  width: 40px;
  height: 40px;
  border-radius: 11px;
  display: grid;
  place-items: center;
  flex-shrink: 0;
}
.pending-icon.tone-amber { background: var(--warning-soft); color: var(--warning-ink); }
.pending-icon.tone-blue { background: var(--primary-soft); color: var(--primary-color); }
.pending-icon.tone-green { background: var(--success-soft); color: var(--success-ink); }
.pending-icon.tone-red { background: var(--danger-soft); color: var(--danger-ink); }
.pending-copy {
  flex: 1;
  min-width: 0;
  display: grid;
  gap: 2px;
}
.pending-copy strong { font-size: 13.5px; font-weight: 650; }
.pending-copy span {
  font-size: 12px;
  color: var(--text-muted);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.pending-count {
  font-size: 20px;
  font-weight: 750;
  font-variant-numeric: tabular-nums;
  color: var(--text-color);
  margin-left: 6px;
}

.dashboard-primary {
  display: grid;
  grid-template-columns: minmax(0, 1.65fr) minmax(320px, 1fr);
  gap: 18px;
}
.dashboard-secondary {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 18px;
}
.recent-reports-card { overflow: hidden; }
.recent-report-list { list-style: none; padding: 4px 22px 10px; }
.recent-report-list li + li { border-top: 1px solid var(--border-color); }
.recent-report {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  padding: 15px 0;
  background: none;
  border: 0;
  text-align: left;
  color: inherit;
}
.recent-report:hover .recent-report-copy strong { color: var(--primary-color); }
.recent-report-icon {
  display: grid;
  place-items: center;
  flex-shrink: 0;
  width: 38px;
  height: 38px;
  border-radius: 10px;
  background: var(--primary-soft);
  color: var(--primary-color);
}
.recent-report-copy { display: grid; gap: 3px; min-width: 0; flex: 1; }
.recent-report-copy strong { font-size: 13px; font-weight: 650; }
.recent-report-copy > span {
  font-size: 12px;
  color: var(--text-muted);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.recent-report-copy time { font-size: 11.5px; color: var(--text-muted); }
.recent-report-id { font-weight: 500; color: var(--text-muted); font-size: 12px; }
.recent-skeleton { padding: 20px 22px; display: grid; gap: 12px; }

@media (max-width: 1199px) {
  .dashboard-primary { grid-template-columns: minmax(0, 1fr); }
}
@media (max-width: 899px) {
  .pending-grid,
  .dashboard-secondary {
    grid-template-columns: minmax(0, 1fr);
  }
}
@media (max-width: 767px) {
  .last-updated { display: none; }
  .recent-report-id { display: none; }
}
</style>
