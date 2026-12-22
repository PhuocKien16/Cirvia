<template>
  <section class="admin-page" aria-labelledby="audit-title">
    <PageHeader eyebrow="Hệ thống" title="Nhật ký hệ thống" title-id="audit-title"
      subtitle="Tra cứu thao tác quản trị, lý do và thay đổi trạng thái.">
      <template #actions>
        <Button label="Làm mới" outlined severity="secondary" :loading="loading" @click="load()">
          <template #icon><AdminIcon name="refresh" :size="15" /></template>
        </Button>
      </template>
    </PageHeader>
    <div class="surface users-surface" :aria-busy="loading">
      <div class="table-heading">
        <h2>Lịch sử thao tác</h2>
        <span v-if="page" class="count-chip">{{ page.totalElements.toLocaleString('vi-VN') }} sự kiện</span>
      </div>
      <form class="admin-filter-bar" @submit.prevent="apply">
        <div class="admin-filter-row">
          <div class="field search-field">
            <label for="audit-q">Tìm kiếm</label>
            <span class="search-input">
              <span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span>
              <InputText id="audit-q" v-model="filters.q" type="search" maxlength="120" placeholder="Mã sự kiện, người thực hiện, lý do" />
            </span>
          </div>
          <div class="field">
            <label for="audit-action">Thao tác</label>
            <Select v-model="filters.actionType" input-id="audit-action" :options="actionOptions" show-clear
              option-label="label" option-value="value" placeholder="Tất cả thao tác" />
          </div>
          <div class="field">
            <label for="audit-target">Đối tượng</label>
            <Select v-model="filters.targetType" input-id="audit-target" :options="targetOptions" show-clear
              option-label="label" option-value="value" placeholder="Tất cả đối tượng" />
          </div>
        </div>
        <div class="admin-filter-row">
          <div class="field">
            <label for="audit-actor">Mã quản trị viên</label>
            <InputText id="audit-actor" v-model="filters.actorId" placeholder="Tất cả" inputmode="numeric" pattern="[1-9][0-9]*" maxlength="19" />
          </div>
          <div class="field">
            <label for="audit-from">Từ thời điểm</label>
            <InputText id="audit-from" v-model="filters.from" type="datetime-local" />
          </div>
          <div class="field">
            <label for="audit-to">Trước thời điểm</label>
            <InputText id="audit-to" v-model="filters.to" type="datetime-local" />
          </div>
          <Button label="Lọc" type="submit" :disabled="loading">
            <template #icon><AdminIcon name="filter" :size="15" /></template>
          </Button>
          <Button label="Xóa bộ lọc" text severity="secondary" :disabled="loading" @click="reset" />
        </div>
      </form>
      <AdminLoadError v-if="error" :message="error" :needs-login="false" @retry="load()" />
      <div v-else-if="loading" class="loading-rows" role="status" aria-label="Đang tải nhật ký">
        <Skeleton v-for="n in 5" :key="n" height="3.8rem" />
      </div>
      <template v-else-if="page">
        <DataTable :value="page.content" data-key="eventKey" row-hover :table-style="{ minWidth: '56rem' }">
          <template #empty>
            <AdminEmptyState icon="audit" title="Không có sự kiện phù hợp" description="Thử thay đổi thời gian hoặc bộ lọc." />
          </template>
          <Column header="Thời điểm">
            <template #body="{ data }">
              <time :datetime="data.occurredAt">{{ contentDate(data.occurredAt) }}</time>
              <small>{{ data.eventKey }}</small>
            </template>
          </Column>
          <Column header="Người thực hiện">
            <template #body="{ data }">
              <div class="actor">
                <UserAvatar v-if="data.actor" :user="data.actor" />
                <div>{{ data.actor?.displayName }}<small>#{{ data.actorId }}</small></div>
              </div>
            </template>
          </Column>
          <Column header="Thao tác">
            <template #body="{ data }">
              <Button :label="actionLabel(data)" text size="small" @click="open(data.eventKey)" />
            </template>
          </Column>
          <Column header="Đối tượng">
            <template #body="{ data }">{{ targetLabel(data) }}</template>
          </Column>
          <Column header="Trạng thái sau">
            <template #body="{ data }"><AdminStatusTag v-if="data.newState" :label="data.newState" /><span v-else>—</span></template>
          </Column>
          <Column header="Chi tiết">
            <template #body="{ data }">
              <Button text rounded severity="secondary" :aria-label="'Xem sự kiện ' + data.eventKey" @click="open(data.eventKey)">
                <AdminIcon name="eye" />
              </Button>
            </template>
          </Column>
        </DataTable>
        <Paginator :first="page.number * page.size" :rows="page.size" :total-records="page.totalElements"
          :rows-per-page-options="[10, 20, 50]" @page="load({ ...query, page: $event.page, size: $event.rows })" />
      </template>
    </div>
    <AdminDetailDrawer :visible="!!key" title="Chi tiết sự kiện" :subtitle="key" @update:visible="close">
      <AdminLoadError v-if="detailError" :message="detailError" :needs-login="false" @retry="open(key)" />
      <Skeleton v-else-if="!detail" height="10rem" />
      <template v-else>
        <section class="drawer-section">
          <h3 class="drawer-section-title">{{ actionLabel(detail) }}</h3>
          <dl class="user-detail">
            <dt>Thời điểm</dt><dd>{{ contentDate(detail.occurredAt) }}</dd>
            <dt>Quản trị viên</dt><dd>{{ detail.actor?.displayName }} #{{ detail.actorId }}</dd>
            <dt>Đối tượng</dt><dd>{{ targetLabel(detail) }}</dd>
            <dt>Trước</dt><dd>{{ detail.previousState ?? '—' }}</dd>
            <dt>Sau</dt><dd>{{ detail.newState ?? '—' }}</dd>
          </dl>
        </section>
        <section v-if="detail.reason" class="drawer-section">
          <h3 class="drawer-section-title">Lý do</h3>
          <p class="content-quote">{{ detail.reason }}</p>
        </section>
        <section class="drawer-section">
          <h3 class="drawer-section-title">Tham chiếu</h3>
          <dl class="user-detail">
            <dt>Nguồn</dt><dd>{{ detail.eventSource }}</dd>
            <dt>Nghiệp vụ</dt><dd>{{ detail.relatedType ?? '—' }}<span v-if="detail.relatedId"> #{{ detail.relatedId }}</span></dd>
            <dt>Mã liên kết</dt><dd>{{ detail.correlationId ?? '—' }}</dd>
          </dl>
        </section>
      </template>
    </AdminDetailDrawer>
  </section>
</template>

<script setup lang="ts">
import { onMounted, ref } from 'vue'
import Button from 'primevue/button'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import InputText from 'primevue/inputtext'
import Select from 'primevue/select'
import Skeleton from 'primevue/skeleton'
import Paginator from 'primevue/paginator'
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import AdminStatusTag from '@/shared/components/AdminStatusTag.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import { contentDate } from '@/shared/utils/content-format'
import { actions, targets, type AuditEvent, type AuditQuery } from '../../domain/audit'
import { useAudit } from '../../application/use-audit'

const { page, query, loading, error, key, detail, detailError, load, open, close } = useAudit()
const filters = ref<Omit<AuditQuery, 'page' | 'size'>>({})
const options = (labels: Record<string, string>) => Object.entries(labels).map(([value, label]) => ({ value, label }))
const actionOptions = options(actions)
const targetOptions = options(targets)
const actionLabel = (row: AuditEvent) => actions[row.actionType]
const targetLabel = (row: AuditEvent) => targets[row.targetType] + ' #' + row.targetId
const iso = (value?: string) => value ? new Date(value).toISOString() : undefined

function apply() {
  const { from, to, q, ...rest } = filters.value
  void load({ ...rest, from: iso(from), to: iso(to), q: q?.trim(), page: 0, size: query.value.size })
}

function reset() {
  filters.value = {}
  apply()
}

onMounted(() => load())
</script>

<style scoped>
.field { flex: 1 1 11rem; }
.search-field { flex-grow: 2; }
.actor { display: flex; align-items: center; gap: 10px; overflow-wrap: anywhere; }
small { display: block; margin-top: 4px; color: var(--text-muted); }
</style>
