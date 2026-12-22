<template>
  <section class="admin-page" aria-labelledby="reports-title">
    <PageHeader
      eyebrow="Kiểm duyệt cộng đồng"
      title="Báo cáo vi phạm"
      title-id="reports-title"
      subtitle="Tiếp nhận, tra cứu toàn hệ thống và xét duyệt báo cáo nội dung theo trạng thái chuẩn hóa."
    >
      <template #actions>
        <Button
          label="Làm mới"
          outlined
          severity="secondary"
          :loading="state.loading || state.statsLoading"
          :disabled="review.mutating"
          @click="refresh"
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
      @retry="refresh"
    />

    <Message v-if="state.statsError && !state.needsLogin" severity="warn" :closable="false">
      Chưa tải được thống kê toàn hệ thống. Danh sách báo cáo bên dưới vẫn hoạt động bình thường.
    </Message>

    <!-- 4 Authoritative Report Summary Cards -->
    <div class="metric-grid" :aria-busy="state.statsLoading">
      <MetricCard
        v-for="metric in metrics"
        :key="metric.label"
        :label="metric.label"
        :value="metric.value"
        :icon="metric.icon"
        :tone="metric.tone"
        :loading="state.statsLoading"
        :note="metric.note"
      />
    </div>

    <div class="surface reports-surface" :aria-busy="state.loading">
      <div class="table-heading">
        <div>
          <h2>Hàng đợi báo cáo cộng đồng</h2>
          <p class="supporting">Tìm kiếm và lọc trực tiếp trên máy chủ theo trạng thái, loại đối tượng và lý do báo cáo.</p>
        </div>
        <span v-if="state.loaded" class="count-chip">
          {{ state.total.toLocaleString('vi-VN') }} báo cáo
        </span>
      </div>

      <form class="admin-filter-bar" @submit.prevent="applySearch">
        <div class="admin-filter-row">
          <div class="field search-field">
            <label for="report-search">Tìm kiếm toàn hệ thống</label>
            <div class="search-input">
              <span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span>
              <InputText
                id="report-search"
                v-model="keyword"
                type="search"
                maxlength="120"
                placeholder="Mã báo cáo, mã nội dung, người gửi, tác giả hoặc mô tả..."
                :disabled="review.mutating"
              />
            </div>
          </div>

          <div class="field" style="min-width: 175px">
            <label for="report-state">Trạng thái xử lý</label>
            <Select
              input-id="report-state"
              :model-value="query.state"
              :options="reportStates"
              option-label="label"
              option-value="value"
              placeholder="Tất cả trạng thái"
              :disabled="review.mutating"
              @update:model-value="changeFilter({ state: $event })"
            />
          </div>

          <div class="field" style="min-width: 155px">
            <label for="report-type">Loại đối tượng</label>
            <Select
              input-id="report-type"
              :model-value="query.targetType ?? null"
              :options="types"
              option-label="label"
              option-value="value"
              placeholder="Tất cả loại"
              :disabled="review.mutating"
              @update:model-value="changeFilter({ targetType: $event })"
            />
          </div>

          <div class="field" style="min-width: 205px">
            <label for="report-reason">Lý do báo cáo</label>
            <Select
              input-id="report-reason"
              :model-value="query.reason ?? null"
              :options="reasons"
              option-label="label"
              option-value="value"
              placeholder="Tất cả lý do"
              :disabled="review.mutating"
              @update:model-value="changeFilter({ reason: $event })"
            />
          </div>

          <Button type="submit" label="Tìm" :disabled="review.mutating || state.loading">
            <template #icon>
              <AdminIcon name="search" :size="14" />
            </template>
          </Button>

          <Button
            v-if="hasActiveFilters"
            type="button"
            label="Đặt lại"
            text
            severity="secondary"
            :disabled="review.mutating || state.loading"
            @click="resetFilters"
          />
        </div>
      </form>

      <div
        v-if="state.loading"
        class="loading-rows"
        role="status"
        aria-label="Đang tải danh sách báo cáo"
      >
        <Skeleton v-for="index in 5" :key="index" height="3.8rem" />
      </div>

      <template v-else-if="state.loaded">
        <DataTable
          class="reports-table"
          :value="state.items"
          data-key="id"
          row-hover
          :table-style="{ minWidth: '64rem', width: '100%' }"
          aria-label="Danh sách báo cáo vi phạm"
        >
          <template #empty>
            <AdminEmptyState
              icon="reports"
              title="Không có báo cáo phù hợp"
              description="Thử điều chỉnh từ khóa tìm kiếm, trạng thái hoặc bộ lọc loại nội dung."
            />
          </template>

          <Column header="Mã">
            <template #body="{ data }">
              <strong>#{{ data.id }}</strong>
            </template>
          </Column>

          <Column header="Nội dung bị báo cáo">
            <template #body="{ data }">
              <div class="report-target-cell">
                <span class="report-target-badge">
                  <AdminIcon :name="data.targetType === 'POST' ? 'posts' : 'comments'" :size="13" />
                  <span>{{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId ?? '—' }}</span>
                </span>
                <button type="button" class="report-excerpt" @click="review.open(data.id)">
                  {{ data.targetSnippet ?? unavailableContent }}
                </button>
                <small class="report-muted">
                  Tác giả: {{ data.targetAuthorDisplayName || 'Chưa xác định' }}
                </small>
              </div>
            </template>
          </Column>

          <Column header="Người báo cáo">
            <template #body="{ data }">
              <div class="report-reporter">
                <UserAvatar :user="{ displayName: data.reporterDisplayName }" />
                <div>
                  <strong class="report-person">{{ data.reporterDisplayName }}</strong>
                  <small class="report-muted">ID #{{ data.reporterId }}</small>
                </div>
              </div>
            </template>
          </Column>

          <Column header="Lý do">
            <template #body="{ data }">
              <span class="report-reason">{{ reportReasonLabel(data.reason) }}</span>
              <small v-if="data.detail" class="report-detail-hint">{{ data.detail }}</small>
            </template>
          </Column>

          <Column header="Thời gian gửi">
            <template #body="{ data }">
              <span class="report-date">{{ contentDate(data.createdAt) }}</span>
            </template>
          </Column>

          <Column header="Trạng thái">
            <template #body="{ data }">
              <ReportStateTag :state="data.state" />
            </template>
          </Column>

          <Column header="Người xử lý">
            <template #body="{ data }">
              <span class="report-person">
                {{ data.reviewedById ? `Admin #${data.reviewedById}` : 'Chưa xử lý' }}
              </span>
              <small v-if="data.reviewedAt" class="report-muted">
                {{ contentDate(data.reviewedAt) }}
              </small>
            </template>
          </Column>

          <Column header="Chi tiết" body-class="actions-column">
            <template #body="{ data }">
              <button
                type="button"
                class="view-link-btn"
                :aria-label="`Xem và xử lý báo cáo #${data.id}`"
                @click="review.open(data.id)"
              >
                <span>Xem →</span>
              </button>
            </template>
          </Column>
        </DataTable>

        <Paginator
          :first="query.page * query.size"
          :rows="query.size"
          :total-records="state.total"
          :rows-per-page-options="[5, 10, 20, 50]"
          template="FirstPageLink PrevPageLink PageLinks NextPageLink LastPageLink RowsPerPageDropdown"
          @page="update({ ...query, page: $event.page, size: $event.rows })"
        />
      </template>
    </div>

    <ReportDetailDialog />
  </section>
</template>

<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import InputText from 'primevue/inputtext'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import { contentDate } from '@/shared/utils/content-format'
import { useReports } from '../../application/use-reports'
import { readReportsQuery } from '../../application/report-route'
import { unavailableContent } from '../../application/use-reported-post'
import { useReportReview } from '../../application/use-report-review'
import ReportDetailDialog from '../components/ReportDetailDialog.vue'
import {
  reportReasonLabel,
  reportReasons,
  reportStates,
  type ReportsQuery
} from '../../domain/report'
import ReportStateTag from '../components/ReportStateTag.vue'

const state = useReports()
const review = useReportReview()
const route = useRoute()
const router = useRouter()

const query = computed(() => readReportsQuery(route.query))
const keyword = ref('')

watch(
  () => query.value.q,
  (val) => {
    keyword.value = val ?? ''
  },
  { immediate: true }
)

const types = [
  { label: 'Tất cả loại', value: null },
  { label: 'Bài viết', value: 'POST' },
  { label: 'Bình luận', value: 'COMMENT' }
]
const reasons = [{ label: 'Tất cả lý do', value: null }, ...reportReasons]

const hasActiveFilters = computed(() =>
  Boolean(query.value.state || query.value.targetType || query.value.reason || query.value.q)
)

const metrics = computed(() => [
  {
    label: 'Tổng báo cáo',
    value: state.statistics?.total,
    icon: 'reports',
    tone: 'blue' as const,
    note: state.statistics?.byTargetType
      ? `${state.statistics.byTargetType.POST} bài viết · ${state.statistics.byTargetType.COMMENT} bình luận`
      : 'Toàn hệ thống'
  },
  {
    label: 'Chờ xử lý',
    value: state.statistics?.PENDING,
    icon: 'clock',
    tone: 'amber' as const,
    note: 'Cần quản trị viên đánh giá'
  },
  {
    label: 'Đã xem xét & giải quyết',
    value: state.statistics
      ? state.statistics.REVIEWED + state.statistics.RESOLVED
      : undefined,
    icon: 'check',
    tone: 'green' as const,
    note: state.statistics
      ? `${state.statistics.REVIEWED} đã xem · ${state.statistics.RESOLVED} giải quyết`
      : 'Toàn hệ thống'
  },
  {
    label: 'Đã bác bỏ',
    value: state.statistics?.DISMISSED,
    icon: 'x-circle',
    tone: 'slate' as const,
    note: 'Không đủ căn cứ vi phạm'
  }
])

function update(value: ReportsQuery) {
  if (review.mutating) return
  void router.push({
    query: {
      page: value.page || undefined,
      size: value.size === 10 ? undefined : value.size,
      state: value.state || undefined,
      targetType: value.targetType || undefined,
      reason: value.reason || undefined,
      q: value.q?.trim() || undefined
    }
  })
}

function changeFilter(patch: Partial<ReportsQuery>) {
  update({ ...query.value, ...patch, page: 0 })
}

function applySearch() {
  update({ ...query.value, q: keyword.value.trim() || undefined, page: 0 })
}

function resetFilters() {
  keyword.value = ''
  update({ page: 0, size: query.value.size, state: null })
}

function refresh() {
  if (review.mutating) return
  void state.load(query.value, true)
  void state.loadStatistics(true)
}

watch(
  query,
  (value) => {
    void state.load(value)
    void state.loadStatistics()
  },
  { immediate: true }
)

watch([() => state.loaded, () => review.mutating], ([loaded, mutating]) => {
  if (loaded && !mutating && state.query.page !== query.value.page) {
    update(state.query)
  }
})
</script>

<style scoped>
.reports-surface { padding: 22px 22px 6px; min-width: 0; }
.report-target-cell { display: grid; gap: 4px; justify-items: start; }
.report-target-badge {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 11.5px;
  font-weight: 650;
  color: var(--primary-color);
  background: var(--primary-soft);
  padding: 2px 8px;
  border-radius: 999px;
}
.report-excerpt {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  border: 0;
  background: none;
  color: var(--text-color);
  text-align: left;
  line-height: 1.55;
  min-width: 190px;
  max-width: 310px;
  overflow-wrap: anywhere;
  font-weight: 500;
}
.report-excerpt:hover { color: var(--primary-color); }
.report-reporter { display: flex; gap: 10px; align-items: center; }
.report-muted { display: block; color: var(--text-muted); font-size: 11.5px; }
.report-person { display: block; font-size: 13px; font-weight: 600; }
.report-date { display: block; font-size: 12px; color: var(--text-muted); }
.report-reason { display: block; font-weight: 600; font-size: 13px; }
.report-detail-hint {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 1;
  overflow: hidden;
  max-width: 190px;
  font-size: 11.5px;
  color: var(--text-muted);
}
@media (max-width: 767px) {
  .reports-surface { padding: 16px 14px 4px; }
}
</style>
