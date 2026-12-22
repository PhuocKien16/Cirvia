<template>
  <section class="admin-page" aria-labelledby="moderation-title">
    <PageHeader
      eyebrow="Kiểm duyệt thông minh"
      title="Trung tâm kiểm duyệt AI"
      title-id="moderation-title"
      subtitle="AI hỗ trợ đánh giá · Quản trị viên quyết định"
    >
      <template #badge>
        <span class="soft-badge">
          <AdminIcon name="eye" :size="14" />
          <span>Chỉ quan sát</span>
        </span>
      </template>
      <template #actions>
        <Button
          label="Làm mới"
          outlined
          severity="secondary"
          :loading="state.loading || state.queueLoading"
          @click="refreshCurrentWorkspace"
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
      @retry="state.load()"
    />

    <!-- Critical persistence failure remains visible across all tabs -->
    <Message v-if="state.status?.persistencePending" severity="error" :closable="false">
      Cảnh báo quan trọng: Có {{ state.status.persistencePending }} kết quả AI chưa ghi được vào cơ sở dữ liệu. Hệ thống đang tự động thử ghi lại; vui lòng kiểm tra kết nối DB trước khi khởi động lại Backend.
    </Message>

    <!-- Compact non-intrusive notice if AI is disabled on Backend -->
    <div
      v-if="state.status && (!state.status.enabled || !state.status.keyConfigured)"
      class="compact-ai-banner"
      role="status"
    >
      <AdminIcon name="warning" :size="16" />
      <span>
        {{
          !state.status.enabled
            ? 'AI Moderation đang tắt trên Backend (lịch sử đã lưu vẫn tra cứu bình thường).'
            : 'Backend chưa cấu hình OPENAI_API_KEY cho nội dung mới.'
        }}
      </span>
      <button type="button" class="view-link-btn" @click="selectTab('status')">
        Xem Trạng thái AI →
      </button>
    </div>

    <!-- 4 KPI Cards (clearly labeled scope) -->
    <div class="metric-grid" :aria-busy="state.loading">
      <MetricCard
        label="Đã phân tích"
        :value="state.statistics?.completed"
        icon="moderation"
        tone="blue"
        :loading="state.loading"
        :note="scopeLabel"
      />
      <MetricCard
        label="Cần xem xét"
        :value="state.statistics?.needsReview"
        icon="reports"
        tone="amber"
        :loading="state.loading"
        note="Gợi ý REVIEW từ AI (theo bộ lọc)"
      />
      <MetricCard
        label="Ưu tiên cao"
        :value="state.statistics?.highPriority"
        icon="warning"
        tone="red"
        :loading="state.loading"
        note="Mức HIGH theo quy tắc Backend"
      />
      <MetricCard
        label="Phân tích thất bại"
        :value="failedTotal"
        icon="x-circle"
        tone="slate"
        :loading="state.loading"
        :note="failedBreakdownNote"
      />
    </div>

    <!-- 4 Workspace Tabs -->
    <nav class="admin-tabs" role="tablist" aria-label="Phân khu Trung tâm kiểm duyệt AI">
      <button
        v-for="tab in tabs"
        :key="tab.id"
        type="button"
        role="tab"
        class="admin-tab"
        :class="{ 'is-active': activeTab === tab.id }"
        :aria-selected="activeTab === tab.id"
        @click="selectTab(tab.id)"
      >
        <AdminIcon :name="tab.icon" :size="16" />
        <span>{{ tab.label }}</span>
        <span v-if="tab.count !== null && tab.count !== undefined" class="admin-tab-count">
          {{ tab.count.toLocaleString('vi-VN') }}
        </span>
      </button>
    </nav>

    <!-- TAB 1: Hàng đợi kiểm duyệt -->
    <ModerationQueue v-if="activeTab === 'queue' && state.status?.storageState === 'READY'" />

    <!-- TAB 2: Lịch sử phân tích -->
    <section
      v-else-if="activeTab === 'history'"
      class="surface moderation-results"
      :aria-busy="state.loading"
      aria-labelledby="analysis-list-title"
    >
      <div class="table-heading">
        <div>
          <h2 id="analysis-list-title">Lịch sử phân tích nội dung</h2>
          <p class="supporting">{{ scopeNote }}</p>
        </div>
        <span v-if="state.page" class="count-chip">
          {{ state.page.totalElements.toLocaleString('vi-VN') }} bản ghi
        </span>
      </div>

      <!-- Primary + Collapsible Secondary Filter Architecture -->
      <form class="admin-filter-bar" @submit.prevent="apply">
        <div class="admin-filter-row">
          <div class="field search-field">
            <label for="ai-query">Tìm kiếm</label>
            <div class="search-input">
              <span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span>
              <InputText
                id="ai-query"
                v-model="filters.q"
                maxlength="120"
                type="search"
                placeholder="Tìm mã nội dung, modr-… hoặc nhóm vi phạm..."
              />
            </div>
          </div>

          <div class="field" style="min-width: 155px">
            <label for="ai-type">Loại nội dung</label>
            <Select
              input-id="ai-type"
              v-model="filters.targetType"
              :options="types"
              option-label="label"
              option-value="value"
              placeholder="Tất cả nội dung"
            />
          </div>

          <div class="field" style="min-width: 165px">
            <label for="ai-state">Trạng thái AI</label>
            <Select
              input-id="ai-state"
              v-model="filters.analysisStatus"
              :options="statuses"
              option-label="label"
              option-value="value"
              placeholder="Tất cả trạng thái"
            />
          </div>

          <div class="field" style="min-width: 155px">
            <label for="ai-priority">Mức ưu tiên</label>
            <Select
              input-id="ai-priority"
              v-model="filters.priorityLevel"
              :options="priorities"
              option-label="label"
              option-value="value"
              placeholder="Mọi mức ưu tiên"
            />
          </div>

          <Button
            type="button"
            :label="advancedOpen ? 'Ẩn lọc nâng cao' : 'Bộ lọc nâng cao'"
            outlined
            severity="secondary"
            @click="advancedOpen = !advancedOpen"
          >
            <template #icon>
              <AdminIcon name="sliders" :size="15" />
            </template>
          </Button>

          <Button type="submit" label="Áp dụng" :disabled="state.loading">
            <template #icon>
              <AdminIcon name="filter" :size="14" />
            </template>
          </Button>

          <Button
            v-if="activeFilterChips.length > 0"
            type="button"
            label="Đặt lại"
            text
            severity="secondary"
            :disabled="state.loading"
            @click="reset"
          />
        </div>

        <!-- Collapsible Secondary Filters -->
        <div v-if="advancedOpen" class="advanced-drawer">
          <div class="field">
            <label for="ai-action">Gợi ý AI</label>
            <Select
              input-id="ai-action"
              v-model="filters.recommendedAction"
              :options="actionOptions"
              option-label="label"
              option-value="value"
              placeholder="Tất cả gợi ý"
            />
          </div>

          <div class="field">
            <label for="ai-category">Nhóm phát hiện</label>
            <Select
              input-id="ai-category"
              v-model="filters.category"
              :options="categories"
              option-label="label"
              option-value="value"
              placeholder="Tất cả nhóm vi phạm"
            />
          </div>

          <div class="field">
            <label for="ai-scope">Phạm vi phiên bản</label>
            <Select
              input-id="ai-scope"
              v-model="filters.view"
              :options="scopes"
              option-label="label"
              option-value="value"
            />
          </div>

          <div class="field">
            <label for="ai-order">Thứ tự sắp xếp</label>
            <Select
              input-id="ai-order"
              v-model="filters.order"
              :options="orders"
              option-label="label"
              option-value="value"
            />
          </div>

          <div class="field">
            <label for="ai-model">Model</label>
            <InputText
              id="ai-model"
              v-model="filters.model"
              maxlength="200"
              placeholder="omni-moderation-latest"
            />
          </div>

          <div class="field">
            <label for="ai-from">Từ thời điểm</label>
            <InputText id="ai-from" v-model="filters.from" type="datetime-local" />
          </div>

          <div class="field">
            <label for="ai-to">Đến trước thời điểm</label>
            <InputText id="ai-to" v-model="filters.to" type="datetime-local" />
          </div>
        </div>

        <!-- Active Filter Chips -->
        <div v-if="activeFilterChips.length > 0" class="admin-filter-chips" aria-label="Bộ lọc đang áp dụng">
          <span v-for="chip in activeFilterChips" :key="chip.key" class="filter-chip">
            <span>{{ chip.label }}</span>
            <button
              type="button"
              :aria-label="`Gỡ bộ lọc ${chip.label}`"
              @click="removeChip(chip.key)"
            >
              <AdminIcon name="x" :size="13" />
            </button>
          </span>
        </div>
      </form>

      <div
        v-if="state.loading"
        class="loading-rows"
        role="status"
        aria-label="Đang tải lịch sử phân tích AI"
      >
        <Skeleton v-for="i in 5" :key="i" height="3.8rem" />
      </div>

      <template v-else-if="state.page">
        <DataTable
          :value="state.page.content"
          data-key="id"
          row-hover
          class="moderation-table"
          :table-style="{ minWidth: '66rem' }"
          aria-label="Bảng kết quả phân tích AI"
        >
          <template #empty>
            <AdminEmptyState
              icon="moderation"
              title="Chưa có bản phân tích AI phù hợp"
              :description="
                state.status?.enabled && state.status.keyConfigured
                  ? 'Thử điều chỉnh bộ lọc hoặc làm mới sau khi hệ thống xử lý nội dung mới.'
                  : 'Kho lịch sử hiện chưa có bản ghi khớp bộ lọc đã chọn.'
              "
            />
          </template>

          <Column header="Nội dung">
            <template #body="{ data }">
              <div class="analysis-source">
                <button type="button" class="source-title" @click="state.open(data.id)">
                  {{ data.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }} #{{ data.targetId }}
                </button>
                <small>{{ data.authorName || 'Chưa có thông tin tác giả' }}</small>
                <p>{{ data.excerpt ?? sourceMessage(data.sourceState) }}</p>
                <div class="row-subtags">
                  <ContentStatus
                    v-if="data.publicationStatus && data.contentAvailable"
                    :value="data.publicationStatus"
                  />
                  <Tag
                    v-if="data.sourceState !== 'CURRENT'"
                    :value="sourceLabel(data.sourceState)"
                    severity="warn"
                  />
                </div>
              </div>
            </template>
          </Column>

          <Column header="Trạng thái AI">
            <template #body="{ data }">
              <Tag
                :value="analysisLabel(data.analysisStatus)"
                :severity="analysisSeverity(data.analysisStatus)"
              />
              <small v-if="data.errorCode" class="cell-sub">{{ providerError(data.errorCode) }}</small>
              <small v-if="data.jobStatus === 'SUPERSEDED'" class="cell-sub">Phiên bản cũ</small>
            </template>
          </Column>

          <Column header="Mức ưu tiên">
            <template #body="{ data }">
              <Tag
                v-if="data.priorityLevel"
                :value="priorityLabel(data.priorityLevel)"
                :severity="prioritySeverity(data.priorityLevel)"
              />
              <span v-else class="muted">—</span>
            </template>
          </Column>

          <Column header="Gợi ý & Nhóm cờ">
            <template #body="{ data }">
              <strong class="action-text">{{ actionLabel(data.recommendedAction) }}</strong>
              <div class="category-tags">
                <Tag
                  v-for="cat in data.detectedCategories.slice(0, 3)"
                  :key="cat"
                  :value="categoryLabel(cat)"
                  severity="secondary"
                />
                <Tag
                  v-if="data.detectedCategories.length > 3"
                  :value="`+${data.detectedCategories.length - 3}`"
                  severity="secondary"
                />
                <span v-if="!data.detectedCategories.length" class="muted">
                  {{ data.analysisStatus === 'COMPLETED' ? 'Không gắn cờ' : '—' }}
                </span>
              </div>
            </template>
          </Column>

          <Column header="Thời gian">
            <template #body="{ data }">
              <span class="time-text">{{ contentDate(data.evaluatedAt) }}</span>
              <small class="cell-sub">{{ data.model ?? '—' }}</small>
            </template>
          </Column>

          <Column header="Chi tiết" class="actions-column">
            <template #body="{ data }">
              <button
                type="button"
                class="view-link-btn"
                :aria-label="`Xem chi tiết phân tích AI #${data.id}`"
                @click="state.open(data.id)"
              >
                <span>Xem →</span>
              </button>
            </template>
          </Column>
        </DataTable>

        <Paginator
          :first="state.params.page * state.params.size"
          :rows="state.params.size"
          :total-records="state.page.totalElements"
          :rows-per-page-options="[5, 10, 20, 50]"
          @page="state.load({ ...state.params, page: $event.page, size: $event.rows })"
        />
      </template>
    </section>

    <!-- TAB 3: AI Test Lab -->
    <ModerationTestLab v-else-if="activeTab === 'lab' && !state.needsLogin" />

    <!-- TAB 4: Trạng thái AI -->
    <ModerationStatusPanel
      v-else-if="activeTab === 'status'"
      :status="state.status"
      :statistics="state.statistics"
    />

    <!-- Right-side Detail Drawer -->
    <ModerationDetailDrawer
      @open-post="openPost"
      @manage-source="manageSource"
      @open-reports="openReports"
    />

    <PostDetailDialog />
  </section>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import InputText from 'primevue/inputtext'
import Message from 'primevue/message'
import Paginator from 'primevue/paginator'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon, { type AdminIconName } from '@/shared/components/AdminIcon.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import { contentDate } from '@/shared/utils/content-format'
import { usePostDetail } from '@/features/posts/application/use-post-detail'
import PostDetailDialog from '@/features/posts/presentation/components/PostDetailDialog.vue'
import ModerationQueue from '../components/ModerationQueue.vue'
import ModerationTestLab from '../components/ModerationTestLab.vue'
import ModerationStatusPanel from '../components/ModerationStatusPanel.vue'
import ModerationDetailDrawer from '../components/ModerationDetailDrawer.vue'
import { useModeration } from '../../application/use-moderation'
import { initialJobQuery, initialModerationQuery, type ModerationQuery } from '../../domain/moderation'
import {
  actionLabel,
  analysisLabel,
  analysisSeverity,
  categoryLabel,
  categories,
  orders,
  priorities,
  priorityLabel,
  prioritySeverity,
  providerError,
  scopes,
  sourceLabel,
  sourceMessage,
  statuses,
  types
} from '../moderation-format'

type ModerationTabId = 'queue' | 'history' | 'lab' | 'status'

const VALID_TABS: ModerationTabId[] = ['queue', 'history', 'lab', 'status']

const state = useModeration()
const router = useRouter()
const route = useRoute()
const post = usePostDetail()

const activeTab = ref<ModerationTabId>('history')
const advancedOpen = ref(false)
const filters = reactive<ModerationQuery>(initialModerationQuery())

const actionOptions = [
  { label: 'Tất cả gợi ý AI', value: '' },
  { label: 'Cần Admin xem xét (REVIEW)', value: 'REVIEW' },
  { label: 'Gợi ý cảnh báo (WARNING)', value: 'WARNING' },
  { label: 'Chưa cần xem xét (ALLOW)', value: 'ALLOW' }
]

const tabs = computed<Array<{ id: ModerationTabId; label: string; icon: AdminIconName; count?: number | null }>>(() => [
  {
    id: 'queue',
    label: 'Hàng đợi kiểm duyệt',
    icon: 'inbox',
    count: state.queue
      ? state.queue.counts.queued + state.queue.counts.processing + state.queue.counts.failed
      : null
  },
  {
    id: 'history',
    label: 'Lịch sử phân tích',
    icon: 'moderation',
    count: state.page?.totalElements ?? null
  },
  {
    id: 'lab',
    label: 'AI Test Lab',
    icon: 'flask',
    count: null
  },
  {
    id: 'status',
    label: 'Trạng thái AI',
    icon: 'activity',
    count: null
  }
])

const hasActiveHistoryFilter = computed(() => activeFilterChips.value.length > 0)

const scopeLabel = computed(() =>
  hasActiveHistoryFilter.value
    ? 'Theo bộ lọc lịch sử đang chọn'
    : state.params.view === 'current'
      ? 'Toàn bộ phiên bản hiện tại'
      : 'Toàn bộ lịch sử đã lưu'
)

const scopeNote = computed(() =>
  state.params.view === 'current'
    ? 'Hiển thị bản phân tích mới nhất của từng nội dung theo bộ lọc hiện tại.'
    : 'Hiển thị toàn bộ các lượt phân tích lịch sử theo bộ lọc hiện tại.'
)

const failedTotal = computed(() => {
  if (!state.statistics) return null
  return state.statistics.failed + state.statistics.unavailable
})

const failedBreakdownNote = computed(() => {
  if (!state.statistics) return 'Lỗi hoặc quá hạn phản hồi'
  return `${state.statistics.failed} lỗi · ${state.statistics.unavailable} tạm ngưng`
})

interface FilterChip {
  key: keyof ModerationQuery
  label: string
}

const activeFilterChips = computed<FilterChip[]>(() => {
  const chips: FilterChip[] = []
  const p = state.params
  if (p.q) chips.push({ key: 'q', label: `Từ khóa: "${p.q}"` })
  if (p.targetType) {
    chips.push({
      key: 'targetType',
      label: `Loại: ${p.targetType === 'POST' ? 'Bài viết' : 'Bình luận'}`
    })
  }
  if (p.analysisStatus) {
    chips.push({ key: 'analysisStatus', label: `Trạng thái: ${analysisLabel(p.analysisStatus)}` })
  }
  if (p.priorityLevel) {
    chips.push({ key: 'priorityLevel', label: `Ưu tiên: ${priorityLabel(p.priorityLevel)}` })
  }
  if (p.recommendedAction) {
    chips.push({ key: 'recommendedAction', label: `Gợi ý: ${actionLabel(p.recommendedAction)}` })
  }
  if (p.category) {
    chips.push({ key: 'category', label: `Nhóm: ${categoryLabel(p.category)}` })
  }
  if (p.model) {
    chips.push({ key: 'model', label: `Model: ${p.model}` })
  }
  if (p.view === 'history') {
    chips.push({ key: 'view', label: 'Phạm vi: Toàn bộ lịch sử' })
  }
  if (p.from) chips.push({ key: 'from', label: `Từ: ${p.from}` })
  if (p.to) chips.push({ key: 'to', label: `Đến: ${p.to}` })
  return chips
})

watch(
  () => state.params,
  (val) => Object.assign(filters, val),
  { deep: true }
)

function selectTab(tab: ModerationTabId) {
  if (activeTab.value === tab) return
  activeTab.value = tab
  void router.replace({ query: { ...route.query, tab } })
}

function apply() {
  void state.load({
    ...filters,
    q: filters.q.trim(),
    page: 0,
    size: state.params.size
  })
}

function removeChip(key: keyof ModerationQuery) {
  const defaults = initialModerationQuery()
  const next: ModerationQuery = {
    ...state.params,
    [key]: defaults[key],
    page: 0
  }
  Object.assign(filters, next)
  void state.load(next)
}

function reset() {
  const clean = initialModerationQuery()
  Object.assign(filters, clean)
  void state.load(clean)
}

function refreshCurrentWorkspace() {
  if (activeTab.value === 'queue') {
    void state.loadQueue()
  } else {
    void state.load()
  }
}

function openPost(postId: number) {
  state.close()
  void post.open(postId)
}

function manageSource() {
  const row = state.detail?.analysis
  if (!row) return
  state.close()
  void router.push(
    row.targetType === 'COMMENT'
      ? { name: 'comments', query: row.postId ? { postId: String(row.postId) } : undefined }
      : { name: 'posts', query: { q: String(row.targetId) } }
  )
}

function openReports(targetType: 'POST' | 'COMMENT', targetId: number) {
  state.close()
  void router.push({
    name: 'reports',
    query: { targetType, q: String(targetId) }
  })
}

onMounted(async () => {
  const qTab = String(route.query.tab ?? '') as ModerationTabId
  if (VALID_TABS.includes(qTab)) {
    activeTab.value = qTab
  }

  const initialQuery = initialModerationQuery()
  if (typeof route.query.q === 'string') initialQuery.q = route.query.q
  if (route.query.targetType === 'POST' || route.query.targetType === 'COMMENT') {
    initialQuery.targetType = route.query.targetType
  }
  if (
    route.query.recommendedAction === 'REVIEW' ||
    route.query.recommendedAction === 'WARNING' ||
    route.query.recommendedAction === 'ALLOW'
  ) {
    initialQuery.recommendedAction = route.query.recommendedAction
    advancedOpen.value = true
  }
  Object.assign(filters, initialQuery)
  await state.load(initialQuery)

  if (typeof route.query.jobStatus === 'string' && route.query.jobStatus) {
    await state.loadQueue({ ...initialJobQuery(), jobStatus: route.query.jobStatus })
  }
})

onBeforeUnmount(() => {
  state.clear()
  post.close()
})
</script>

<style scoped>
.compact-ai-banner {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  padding: 11px 16px;
  border-radius: var(--radius-md);
  border: 1px solid color-mix(in srgb, var(--warning-color) 32%, var(--border-color));
  background: var(--warning-soft);
  color: var(--warning-ink);
  font-size: 13px;
}
.compact-ai-banner > span { flex: 1; min-width: 200px; }
.moderation-results { padding: 22px 22px 6px; min-width: 0; }
.advanced-drawer {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
  padding: 16px;
  border-radius: var(--radius-md);
  border: 1px solid var(--border-color);
  background: var(--surface-subtle);
}
.analysis-source {
  min-width: 220px;
  max-width: 340px;
  display: grid;
  justify-items: start;
  gap: 5px;
}
.source-title {
  background: none;
  border: 0;
  padding: 0;
  color: var(--primary-color);
  font-weight: 700;
  font-size: 13.5px;
  text-align: left;
}
.source-title:hover { text-decoration: underline; }
.analysis-source p {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  font-size: 12.5px;
  color: var(--text-color);
  overflow-wrap: anywhere;
}
.row-subtags, .category-tags { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 4px; }
.action-text { display: block; font-size: 12.5px; font-weight: 650; }
.time-text { display: block; font-size: 12.5px; }
.muted, .analysis-source small, .cell-sub { color: var(--text-muted); font-size: 11.5px; }
.cell-sub { display: block; margin-top: 4px; max-width: 190px; }

@media (max-width: 1199px) {
  .advanced-drawer { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 767px) {
  .moderation-results { padding: 16px 14px 4px; }
  .advanced-drawer { grid-template-columns: minmax(0, 1fr); }
}
</style>
