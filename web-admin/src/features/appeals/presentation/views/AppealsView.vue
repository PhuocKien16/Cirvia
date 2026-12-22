<template>
  <section class="admin-page" aria-labelledby="appeals-title">
    <PageHeader
      eyebrow="Quy trình công bằng & minh bạch"
      title="Khiếu nại người dùng"
      title-id="appeals-title"
      subtitle="Xem xét yêu cầu khiếu nại quyết định ẩn nội dung, đối chiếu lịch sử xử lý và khôi phục nội dung khi đủ điều kiện."
    >
      <template #actions>
        <Button
          label="Làm mới"
          outlined
          severity="secondary"
          :loading="s.busy"
          @click="s.list(s.appeals?.number ?? 0)"
        >
          <template #icon>
            <AdminIcon name="refresh" :size="15" />
          </template>
        </Button>
      </template>
    </PageHeader>

    <!-- 3 Authoritative Appeal Summary Cards -->
    <div class="metric-grid-3" :aria-busy="s.busy">
      <MetricCard
        label="Chờ xử lý"
        :value="s.appealStatistics?.SUBMITTED"
        icon="clock"
        tone="amber"
        :loading="s.busy && !s.appealStatistics"
        note="Khiếu nại đang chờ quản trị viên quyết định"
      />
      <MetricCard
        label="Đã chấp nhận"
        :value="s.appealStatistics?.ACCEPTED"
        icon="check"
        tone="green"
        :loading="s.busy && !s.appealStatistics"
        note="Nội dung đã được khôi phục nguyên vẹn"
      />
      <MetricCard
        label="Đã từ chối"
        :value="s.appealStatistics?.REJECTED"
        icon="x-circle"
        tone="slate"
        :loading="s.busy && !s.appealStatistics"
        note="Giữ nguyên quyết định ẩn nội dung"
      />
    </div>

    <div class="surface appeal-surface" :aria-busy="s.busy">
      <div class="table-heading">
        <div>
          <h2>Danh sách hồ sơ khiếu nại</h2>
          <p class="supporting">Hỗ trợ lọc theo trạng thái, loại đối tượng và tìm kiếm toàn hệ thống.</p>
        </div>
        <span v-if="s.appeals" class="count-chip">
          {{ s.appeals.totalElements.toLocaleString('vi-VN') }} hồ sơ
        </span>
      </div>

      <form class="admin-filter-bar" @submit.prevent="applyFilters">
        <div class="admin-filter-row">
          <div class="field search-field">
            <label for="appeal-search">Tìm kiếm khiếu nại</label>
            <div class="search-input">
              <span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span>
              <InputText
                id="appeal-search"
                v-model="s.keyword"
                type="search"
                maxlength="120"
                placeholder="Mã khiếu nại, mã nội dung, tên/email chủ sở hữu hoặc lý do..."
                :disabled="s.busy"
              />
            </div>
          </div>

          <div class="field" style="min-width: 175px">
            <label for="appeal-status">Trạng thái khiếu nại</label>
            <Select
              input-id="appeal-status"
              v-model="s.status"
              :options="statuses"
              option-label="label"
              option-value="value"
              :disabled="s.busy"
              @update:model-value="applyFilters"
            />
          </div>

          <div class="field" style="min-width: 165px">
            <label for="appeal-target">Loại nội dung</label>
            <Select
              input-id="appeal-target"
              v-model="s.targetType"
              :options="targetTypes"
              option-label="label"
              option-value="value"
              :disabled="s.busy"
              @update:model-value="applyFilters"
            />
          </div>

          <Button type="submit" label="Tìm" :disabled="s.busy">
            <template #icon>
              <AdminIcon name="search" :size="14" />
            </template>
          </Button>

          <Button
            v-if="s.keyword || s.targetType || s.status !== 'SUBMITTED'"
            type="button"
            label="Đặt lại"
            text
            severity="secondary"
            :disabled="s.busy"
            @click="resetFilters"
          />
        </div>
      </form>

      <Message v-if="s.error && !selected" severity="error" :closable="false" style="margin-bottom: 14px">
        {{ s.error }}
      </Message>

      <Message v-if="s.appeals && !s.appealStatistics && !s.busy" severity="warn" :closable="false">
        Chưa tải được thống kê khiếu nại. Chọn Làm mới để thử lại.
      </Message>
      <div v-if="s.busy && !s.appeals" class="loading-rows" role="status" aria-label="Đang tải khiếu nại">
        <Skeleton v-for="n in 4" :key="n" height="3.8rem" />
      </div>

      <template v-else-if="s.appeals">
        <DataTable
          :value="s.appeals?.content ?? []"
          data-key="appeal.id"
          row-hover
          :table-style="{ minWidth: '64rem', width: '100%' }"
          aria-label="Danh sách khiếu nại người dùng"
        >
          <template #empty>
            <AdminEmptyState
              icon="appeals"
              title="Chưa có hồ sơ khiếu nại khớp bộ lọc"
              description="Đổi trạng thái lọc sang Tất cả hoặc thử từ khóa tìm kiếm khác."
            />
          </template>

          <Column header="Mã">
            <template #body="{ data }">
              <strong>#{{ data.appeal.id }}</strong>
            </template>
          </Column>

          <Column header="Người khiếu nại">
            <template #body="{ data }">
              <div class="appeal-user-cell">
                <UserAvatar
                  :user="{
                    displayName: ownerName(data),
                    avatarId: data.owner?.avatarId ?? null
                  }"
                />
                <div>
                  <strong>{{ ownerName(data) }}</strong>
                  <small>{{ data.owner?.email || `ID #${data.ownerId}` }}</small>
                </div>
              </div>
            </template>
          </Column>

          <Column header="Đối tượng">
            <template #body="{ data }">
              <span class="target-pill">
                <AdminIcon
                  :name="data.appeal.decision.targetType === 'POST' ? 'posts' : 'comments'"
                  :size="13"
                />
                <span>
                  {{ data.appeal.decision.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }}
                  #{{ data.appeal.decision.targetId }}
                </span>
              </span>
              <small class="cell-sub">Quyết định ẩn #{{ data.appeal.decision.id }}</small>
            </template>
          </Column>

          <Column header="Lý do khiếu nại">
            <template #body="{ data }">
              <button type="button" class="reason-snippet" @click="open(data)">
                {{ data.appeal.reason }}
              </button>
            </template>
          </Column>

          <Column header="Thời gian gửi">
            <template #body="{ data }">
              <span class="date-cell">{{ contentDate(data.appeal.createdAt) }}</span>
            </template>
          </Column>

          <Column header="Trạng thái">
            <template #body="{ data }">
              <Tag :value="statusLabel(data.appeal.status)" :severity="statusSeverity(data.appeal.status)" />
            </template>
          </Column>

          <Column header="Người xét duyệt">
            <template #body="{ data }">
              <template v-if="data.reviewerId">
                <strong class="reviewer-name">{{ reviewerName(data) }}</strong>
                <small class="cell-sub">{{ contentDate(data.appeal.reviewedAt ?? null) }}</small>
              </template>
              <span v-else class="muted-text">Chưa xử lý</span>
            </template>
          </Column>

          <Column header="Chi tiết" body-class="actions-column">
            <template #body="{ data }">
              <button
                type="button"
                class="view-link-btn"
                :aria-label="`Xem xét khiếu nại #${data.appeal.id}`"
                @click="open(data)"
              >
                <span>{{ data.appeal.status === 'SUBMITTED' ? 'Xét duyệt →' : 'Xem →' }}</span>
              </button>
            </template>
          </Column>
        </DataTable>

        <Paginator
          :rows="s.pageSize"
          :total-records="s.appeals?.totalElements ?? 0"
          :first="(s.appeals?.number ?? 0) * s.pageSize"
          :rows-per-page-options="[5, 10, 20, 50]"
          @page="onPageChange"
        />
      </template>
    </div>

    <!-- Appeal Detail Workspace (Right-side Drawer with 7 structured sections) -->
    <AdminDetailDrawer
      :visible="!!selected"
      :title="selected ? `Hồ sơ khiếu nại #${selected.appeal.id}` : 'Xem xét khiếu nại'"
      subtitle="Đối chiếu quyết định ban đầu với yêu cầu của người dùng"
      :dismissable="!s.busy"
      @update:visible="onDrawerVisible"
    >
      <template v-if="selected">
        <!-- 1. Người khiếu nại -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>1. Người khiếu nại</span>
            <Tag
              :value="statusLabel(selected.appeal.status)"
              :severity="statusSeverity(selected.appeal.status)"
            />
          </div>
          <div class="appeal-user-cell">
            <UserAvatar
              :user="{
                displayName: ownerName(selected),
                avatarId: selected.owner?.avatarId ?? null
              }"
            />
            <div>
              <strong>{{ ownerName(selected) }}</strong>
              <small>{{ selected.owner?.email || 'Chưa có email hiển thị' }} · ID #{{ selected.ownerId }}</small>
            </div>
          </div>
        </section>

        <!-- 2. Nội dung gốc -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>2. Nội dung gốc bị ẩn</span>
            <span>
              {{ selected.appeal.decision.targetType === 'POST' ? 'Bài viết' : 'Bình luận' }}
              #{{ selected.appeal.decision.targetId }}
            </span>
          </div>
          <div class="content-quote">
            {{
              selected.appeal.decision.ownText ??
              'Không có văn bản để hiển thị.'
            }}
          </div>
          <ContentMedia v-if="selected.appeal.decision.imageUrls?.length" :urls="selected.appeal.decision.imageUrls" />
          <div class="inline-actions">
            <Button
              label="Xem bài viết liên quan"
              outlined
              size="small"
              @click="postPreview.open(selected.appeal.decision.postId)"
            >
              <template #icon>
                <AdminIcon name="external-link" :size="14" />
              </template>
            </Button>
          </div>
        </section>

        <!-- 3. Quyết định kiểm duyệt ban đầu -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>3. Quyết định kiểm duyệt ban đầu</span>
            <span>Quyết định #{{ selected.appeal.decision.id }}</span>
          </div>
          <dl class="kv-grid" style="margin-bottom: 10px">
            <div class="kv-item">
              <dt>Trạng thái hiệu lực hiện tại</dt>
              <dd>{{ selected.appeal.decision.currentEffectiveVisibility }}</dd>
            </div>
            <div class="kv-item">
              <dt>Thời điểm áp dụng</dt>
              <dd>{{ contentDate(selected.appeal.decision.createdAt ?? null) }}</dd>
            </div>
          </dl>
          <small class="section-sub">Lý do ẩn nội dung đã thông báo cho người dùng:</small>
          <div class="content-quote">{{ selected.appeal.decision.reason }}</div>
        </section>

        <!-- 4. Lý do khiếu nại -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>4. Lý do khiếu nại của người dùng</span>
            <span>{{ contentDate(selected.appeal.createdAt) }}</span>
          </div>
          <div class="content-quote">{{ selected.appeal.reason }}</div>
        </section>

        <!-- 5. Kết quả AI liên quan -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>5. Phân tích AI liên quan</span>
          </div>
          <p class="section-sub">
            Đối chiếu bản phân tích AI (nếu có) của nội dung này trong Trung tâm kiểm duyệt AI.
          </p>
          <Button
            label="Mở lịch sử phân tích AI của nội dung này"
            outlined
            severity="secondary"
            size="small"
            style="margin-top: 8px"
            @click="openRelatedAi(selected)"
          >
            <template #icon>
              <AdminIcon name="moderation" :size="14" />
            </template>
          </Button>
        </section>

        <!-- 6. Lịch sử xử lý (AdminTimeline) -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>6. Dòng thời gian xử lý</span>
          </div>
          <AdminTimeline :items="timelineItems" />
        </section>

        <!-- 7. Quyết định của quản trị viên -->
        <section class="drawer-section">
          <div class="drawer-section-title">
            <span>7. Quyết định của quản trị viên</span>
          </div>

          <Message v-if="s.error" severity="error" :closable="false" style="margin-bottom: 12px">
            {{ s.error }}
          </Message>

          <template v-if="selected.appeal.status === 'SUBMITTED'">
            <p class="section-sub" style="margin-bottom: 12px">
              Chấp nhận khiếu nại sẽ khôi phục nguyên tử nội dung gốc trong cùng một giao dịch và gửi thông báo kết quả tới chủ sở hữu.
            </p>

            <div class="field" style="margin-bottom: 12px">
              <label for="appeal-public-reason">
                Phản hồi chính thức gửi tới người khiếu nại <span class="req">*</span>
              </label>
              <Textarea
                id="appeal-public-reason"
                v-model="s.reason"
                maxlength="1000"
                rows="3"
                :disabled="s.busy"
                placeholder="Nội dung này sẽ được hiển thị cho chủ sở hữu bài viết/bình luận..."
              />
              <small class="char-hint">{{ s.reason.length }}/1000 · Hiển thị cho người dùng</small>
            </div>

            <div class="field" style="margin-bottom: 16px">
              <label for="appeal-private-note">Ghi chú nội bộ quản trị (chỉ ADMIN xem)</label>
              <Textarea
                id="appeal-private-note"
                v-model="s.note"
                maxlength="1000"
                rows="2"
                :disabled="s.busy"
                placeholder="Ghi chú nghiệp vụ nội bộ, tuyệt đối không gửi cho người dùng..."
              />
              <small class="char-hint">{{ s.note.length }}/1000 · Bảo mật nội bộ ADMIN</small>
            </div>

            <div class="decision-actions">
              <Button
                label="Chấp nhận và khôi phục"
                :loading="s.busy"
                :disabled="s.busy || !s.reason.trim()"
                @click="submitDecision('ACCEPTED')"
              >
                <template #icon>
                  <AdminIcon name="check" :size="15" />
                </template>
              </Button>
              <Button
                label="Từ chối khiếu nại"
                severity="danger"
                outlined
                :loading="s.busy"
                :disabled="s.busy || !s.reason.trim()"
                @click="submitDecision('REJECTED')"
              >
                <template #icon>
                  <AdminIcon name="x-circle" :size="15" />
                </template>
              </Button>
            </div>
          </template>

          <template v-else>
            <p class="section-sub">
              Hồ sơ khiếu nại này đã kết thúc với trạng thái
              <strong>{{ statusLabel(selected.appeal.status) }}</strong>
              bởi <strong>{{ reviewerName(selected) }}</strong>.
            </p>
            <div v-if="selected.appeal.reviewReason" class="content-quote" style="margin-top: 8px">
              {{ selected.appeal.reviewReason }}
            </div>
          </template>
        </section>
      </template>
    </AdminDetailDrawer>

    <PostDetailDialog />
  </section>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, shallowRef } from 'vue'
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
import Textarea from 'primevue/textarea'
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import AdminTimeline, { type AdminTimelineEntry } from '@/shared/components/AdminTimeline.vue'
import MetricCard from '@/shared/components/MetricCard.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import ContentMedia from '@/shared/components/ContentMedia.vue'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import { contentDate } from '@/shared/utils/content-format'
import { usePostDetail } from '@/features/posts/application/use-post-detail'
import PostDetailDialog from '@/features/posts/presentation/components/PostDetailDialog.vue'
import { useAppeals } from '@/features/enforcement/application/use-enforcement'
import type { Appeal } from '@/features/enforcement/domain/enforcement'
import { useAdminOverviewBadges } from '@/shared/application/use-admin-overview-badges'

const s = useAppeals()
const route = useRoute()
const router = useRouter()
const postPreview = usePostDetail()
const { refreshOverview } = useAdminOverviewBadges()

const selected = shallowRef<Appeal | null>(null)

const statuses = [
  { value: 'SUBMITTED', label: 'Chờ xử lý' },
  { value: 'ACCEPTED', label: 'Đã chấp nhận' },
  { value: 'REJECTED', label: 'Đã từ chối' },
  { value: '', label: 'Tất cả trạng thái' }
]

const targetTypes = [
  { value: '', label: 'Tất cả nội dung' },
  { value: 'POST', label: 'Bài viết' },
  { value: 'COMMENT', label: 'Bình luận' }
]

const statusLabel = (v: string) => statuses.find((x) => x.value === v)?.label ?? v

function statusSeverity(v: string) {
  if (v === 'ACCEPTED') return 'success'
  if (v === 'REJECTED') return 'danger'
  if (v === 'SUBMITTED') return 'warn'
  return 'secondary'
}

function ownerName(item: Appeal): string {
  return item.owner?.displayName || `Người dùng #${item.ownerId}`
}

function reviewerName(item: Appeal): string {
  if (!item.reviewerId) return 'Chưa xử lý'
  return item.reviewer?.displayName || `Quản trị viên #${item.reviewerId}`
}

function actorName(item: Appeal, actorId: number): string {
  const found = item.actors?.[actorId]
  if (found?.displayName) return `${found.displayName} (#${actorId})`
  if (actorId === item.ownerId && item.owner?.displayName) {
    return `${item.owner.displayName} (#${actorId})`
  }
  return `Tài khoản #${actorId}`
}

const timelineItems = computed<AdminTimelineEntry[]>(() => {
  if (!selected.value) return []
  const item = selected.value
  return item.events.map((ev) => {
    const isSubmit = !ev.before
    const isAccept = ev.after === 'ACCEPTED'
    const title = isSubmit
      ? 'Người dùng gửi yêu cầu khiếu nại'
      : isAccept
        ? 'Quản trị viên chấp nhận & khôi phục nội dung'
        : 'Quản trị viên từ chối khiếu nại'
    const noteLines = [ev.reason]
    if (ev.privateNote) {
      noteLines.push(`[Ghi chú nội bộ ADMIN]: ${ev.privateNote}`)
    }
    return {
      id: ev.id,
      title,
      subtitle: `Thực hiện bởi ${actorName(item, ev.actorId)}`,
      note: noteLines.join('\n'),
      timestamp: contentDate(ev.createdAt),
      icon: isSubmit ? 'appeals' : isAccept ? 'check' : 'x-circle',
      tone: isSubmit ? 'warn' : isAccept ? 'success' : 'danger'
    }
  })
})

function open(a: Appeal) {
  selected.value = a
  s.reason = ''
  s.note = ''
  s.error = ''
}

function onDrawerVisible(visible: boolean) {
  if (!visible && !s.busy) {
    selected.value = null
  }
}

function applyFilters() {
  void s.list(0)
}

function resetFilters() {
  s.status = 'SUBMITTED'
  s.targetType = ''
  s.keyword = ''
  void s.list(0)
}

function onPageChange(event: { page: number; rows: number }) {
  s.pageSize = event.rows
  void s.list(event.page)
}

async function submitDecision(outcome: 'ACCEPTED' | 'REJECTED') {
  if (!selected.value) return
  if (await s.review(selected.value, outcome)) {
    selected.value = null
    void refreshOverview()
  }
}

function openRelatedAi(item: Appeal) {
  const targetType = item.appeal.decision.targetType
  const targetId = String(item.appeal.decision.targetId)
  selected.value = null
  void router.push({
    name: 'moderation',
    query: { tab: 'history', targetType, q: targetId }
  })
}

onMounted(() => {
  if (
    typeof route.query.status === 'string' &&
    ['SUBMITTED', 'ACCEPTED', 'REJECTED', ''].includes(route.query.status)
  ) {
    s.status = route.query.status
  }
  void s.list(0)
})

onBeforeUnmount(() => {
  s.clear()
  postPreview.close()
})
</script>

<style scoped>
.appeal-surface { padding: 22px 22px 6px; min-width: 0; }
.appeal-user-cell { display: flex; align-items: center; gap: 10px; }
.appeal-user-cell strong { display: block; font-size: 13.5px; font-weight: 650; }
.appeal-user-cell small { display: block; font-size: 12px; color: var(--text-muted); }
.target-pill {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  font-weight: 650;
  color: var(--primary-color);
  background: var(--primary-soft);
  padding: 3px 9px;
  border-radius: 999px;
}
.reason-snippet {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  border: 0;
  background: none;
  color: var(--text-color);
  text-align: left;
  max-width: 280px;
  line-height: 1.55;
  overflow-wrap: anywhere;
}
.reason-snippet:hover { color: var(--primary-color); }
.date-cell { font-size: 12px; color: var(--text-muted); }
.reviewer-name { display: block; font-size: 13px; font-weight: 600; }
.cell-sub, .muted-text { display: block; font-size: 11.5px; color: var(--text-muted); margin-top: 2px; }
.section-sub { font-size: 12px; color: var(--text-muted); line-height: 1.55; }
.inline-actions, .decision-actions {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  margin-top: 12px;
}
.char-hint { font-size: 11.5px; color: var(--text-muted); text-align: right; }
.req { color: var(--danger-color); }
@media (max-width: 767px) {
  .appeal-surface { padding: 16px 14px 4px; }
}
</style>
