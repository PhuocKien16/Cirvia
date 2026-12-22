<template>
  <section class="admin-page" aria-labelledby="users-title">
    <PageHeader eyebrow="Quản lý cộng đồng" title="Quản lý người dùng" title-id="users-title" subtitle="Tra cứu hồ sơ và quản lý trạng thái tài khoản.">
    <template #actions>
      <Button label="Làm mới" severity="secondary" outlined :loading="state.loading" :disabled="state.mutating" @click="state.load(true)">
        <template #icon><AdminIcon name="refresh" :size="15" /></template>
      </Button>
    </template></PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="state.load(true)" />
    <Message v-if="notice" severity="success" :closable="true" @close="notice = ''">{{ notice }}</Message>
    <Message v-if="state.loaded && !state.canChangeStatus" severity="info" :closable="false">Khóa/mở khóa chưa sẵn sàng trên máy chủ. Bạn vẫn có thể xem và tìm kiếm người dùng.</Message>
    <div class="surface users-surface" :aria-busy="state.loading">
      <div class="table-heading"><h2>Danh sách người dùng</h2><span v-if="state.loaded" class="count-chip">{{ state.users.length.toLocaleString('vi-VN') }} tài khoản</span></div>
      <div class="users-toolbar admin-filter-row">
        <div class="field search-field"><label for="user-query">Tìm người dùng</label><span class="search-input"><span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span><InputText id="user-query" v-model="query" placeholder="Tên, email hoặc mã người dùng" type="search" :maxlength="120" /></span></div>
        <div class="field"><label for="user-status">Trạng thái</label><Select input-id="user-status" v-model="status" :options="statuses" option-label="label" option-value="value" placeholder="Tất cả trạng thái" /></div>
        <Button v-if="query || status" label="Xóa bộ lọc" severity="secondary" text @click="clearFilters" />
      </div>
      <p class="result-count" aria-live="polite">{{ state.loaded ? `${filtered.length} kết quả trong ${state.users.length} tài khoản` : 'Đang chờ dữ liệu người dùng' }}</p>
      <div v-if="state.loading && !state.loaded" class="loading-rows" role="status" aria-label="Đang tải người dùng"><Skeleton v-for="item in 5" :key="item" height="3.8rem" /></div>
      <template v-else-if="state.loaded">
        <DataTable class="desktop-users" :value="filtered" data-key="id" paginator v-model:first="first" v-model:rows="rows" :rows-per-page-options="[10, 20, 50]" :loading="state.loading" removable-sort :row-hover="true" :table-style="{ minWidth: '48rem', width: '100%' }" paginator-template="FirstPageLink PrevPageLink PageLinks NextPageLink LastPageLink RowsPerPageDropdown" aria-label="Danh sách người dùng">
          <template #empty>
            <AdminEmptyState icon="users" :title="query || status ? 'Không tìm thấy người dùng phù hợp' : 'Chưa có người dùng'"
              :description="query || status ? 'Thử từ khóa hoặc trạng thái khác.' : undefined" />
          </template>
          <Column field="id" header="ID" sortable header-class="id-column" body-class="id-column" />
          <Column field="displayName" header="Người dùng" sortable><template #body="{ data }"><button class="identity-button" @click="selectedId = data.id"><UserAvatar :user="data" /><span><strong>{{ data.displayName || 'Chưa có tên hiển thị' }}</strong><span class="email">{{ data.email }}</span></span></button></template></Column>
          <Column field="status" header="Trạng thái" sortable><template #body="{ data }"><UserStatusTag :status="data.status" /></template></Column>
          <Column field="role" header="Vai trò"><template #body="{ data }"><span :class="data.role === 'ADMIN' ? 'role-admin' : 'role-text'"><AdminIcon v-if="data.role === 'ADMIN'" name="shield-check" :size="14" /> {{ data.role === 'ADMIN' ? 'Quản trị viên' : 'Người dùng' }}</span></template></Column>
          <Column field="createdAt" header="Tham gia" sortable header-class="date-column" body-class="date-column"><template #body="{ data }">{{ joinedDate(data.createdAt) }}</template></Column>
          <Column header="Thao tác" body-class="actions-column"><template #body="{ data }"><RowActions :label="`Thao tác cho người dùng #${data.id}`" :items="userActions(data)" /></template></Column>
        </DataTable>
        <div class="mobile-users">
          <AdminEmptyState v-if="!filtered.length" icon="users" title="Không có tài khoản phù hợp" />
          <article v-for="item in filtered.slice(first, first + rows)" :key="item.id" class="mobile-user"><button class="identity-button" @click="selectedId = item.id"><UserAvatar :user="item" /><span><strong>{{ item.displayName || 'Chưa có tên hiển thị' }}</strong><span class="email">{{ item.email }}</span><span class="supporting">ID {{ item.id }} · {{ item.role === 'ADMIN' ? 'Quản trị viên' : 'Người dùng' }}</span></span></button><div class="mobile-user-actions"><UserStatusTag :status="item.status" /><RowActions :label="`Thao tác cho người dùng #${item.id}`" :items="userActions(item)" /></div></article>
          <Paginator v-model:first="first" :rows="rows" :total-records="filtered.length" :rows-per-page-options="[10, 20, 50]" @page="rows = $event.rows" />
        </div>
      </template>
    </div>
    <AdminDetailDrawer :visible="!!detail" title="Chi tiết người dùng" @update:visible="selectedId = null">
      <template v-if="detail"><div class="detail-identity"><UserAvatar :user="detail" size="xlarge" /><div><h2>{{ detail.displayName || 'Chưa có tên hiển thị' }}</h2><UserStatusTag :status="detail.status" /></div></div><dl class="drawer-section user-detail"><dt>Mã người dùng</dt><dd>{{ detail.id }}</dd><dt>Email</dt><dd>{{ detail.email }}</dd><dt>Vai trò</dt><dd>{{ detail.role === 'ADMIN' ? 'Quản trị viên' : 'Người dùng' }}</dd><dt>Ngày tham gia</dt><dd>{{ joinedDate(detail.createdAt) }}</dd><dt>Tiểu sử</dt><dd class="bio">{{ detail.bio || 'Chưa có thông tin' }}</dd></dl><p v-if="actionReason(detail)" class="supporting">{{ actionReason(detail) }}</p></template>
      <div class="admin-filter-row"><Button label="Đóng" severity="secondary" outlined @click="selectedId = null" /><Button v-if="detail" :label="detail.status === 'ACTIVE' ? 'Khóa tài khoản' : 'Mở khóa tài khoản'" :icon="detail.status === 'ACTIVE' ? 'pi pi-lock' : 'pi pi-lock-open'" :severity="detail.status === 'ACTIVE' ? 'danger' : 'primary'" :disabled="!!actionReason(detail)" @click="prepareChange(detail)" /></div>
    </AdminDetailDrawer>
    <Dialog :visible="!!confirmation" modal :header="confirmation?.status === 'SUSPENDED' ? 'Khóa tài khoản?' : 'Mở khóa tài khoản?'" :closable="!state.mutating" :close-on-escape="!state.mutating" :style="{ width: '30rem' }" :breakpoints="{ '600px': '94vw' }" @update:visible="closeConfirmation">
      <template v-if="confirmation"><p class="confirm-copy">{{ confirmation.status === 'SUSPENDED' ? 'Tài khoản sẽ bị tạm khóa và các phiên đăng nhập hiện tại sẽ được thu hồi.' : 'Tài khoản sẽ được hoạt động trở lại và cần đăng nhập bằng một phiên mới.' }}</p><div class="confirm-account"><strong>{{ confirmation.displayName }}</strong><span>{{ confirmation.email }}</span></div><Message v-if="state.mutationError" severity="error" :closable="false">{{ state.mutationError }}</Message></template>
      <template #footer><Button label="Hủy" severity="secondary" outlined :disabled="state.mutating" @click="closeConfirmation" /><Button :label="confirmation?.status === 'SUSPENDED' ? 'Xác nhận khóa' : 'Xác nhận mở khóa'" :severity="confirmation?.status === 'SUSPENDED' ? 'danger' : 'primary'" :loading="state.mutating" :disabled="state.mutating" @click="confirmChange" /></template>
    </Dialog>
  </section>
</template>
<script setup lang="ts">
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { computed, onMounted, ref, watch } from 'vue'
import Button from 'primevue/button'
import DataTable from 'primevue/datatable'
import Column from 'primevue/column'
import InputText from 'primevue/inputtext'
import Select from 'primevue/select'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import Dialog from 'primevue/dialog'
import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import Paginator from 'primevue/paginator'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import RowActions from '@/shared/components/RowActions.vue'
import type { MenuItem } from 'primevue/menuitem'
import UserStatusTag from '../components/UserStatusTag.vue'
import { useAdminUsers } from '../../application/use-admin-users'
import { filterUsers, type AdminUser } from '../../domain/admin-user'
import { joinedDate } from '../user-formatters'
import type { UserStatus } from '@/features/auth/domain/models/user'
import { useAuth } from '@/features/auth/application/use-auth'
const state = useAdminUsers(), auth = useAuth()
const query = ref(''), status = ref<UserStatus | null>(null), first = ref(0), rows = ref(10)
const selectedId = ref<number | null>(null), notice = ref('')
const confirmation = ref<(Pick<AdminUser, 'id' | 'email' | 'displayName'> & { status: UserStatus }) | null>(null)
const statuses = [{ label: 'Tất cả trạng thái', value: null }, { label: 'Hoạt động', value: 'ACTIVE' }, { label: 'Tạm khóa', value: 'SUSPENDED' }]
const filtered = computed(() => filterUsers(state.users, query.value, status.value))
const detail = computed(() => state.users.find(user => user.id === selectedId.value) ?? null)
watch([query, status], () => { first.value = 0 })
watch(() => state.loaded, value => { if (!value) { selectedId.value = null; confirmation.value = null } })
watch(() => filtered.value.length, count => { if (first.value >= count) first.value = 0 })
function clearFilters() { query.value = ''; status.value = null }
function actionReason(user: AdminUser) {
  if (user.id === auth.user.value?.id) return 'Không thể thay đổi trạng thái tài khoản của chính bạn.'
  if (user.role === 'ADMIN') return 'Tài khoản quản trị viên được bảo vệ.'
  if (!state.canChangeStatus) return 'Tính năng khóa/mở khóa chưa sẵn sàng trên máy chủ.'
  if (state.loading) return 'Đang làm mới dữ liệu người dùng.'
  if (state.mutating) return 'Đang xử lý một thay đổi trạng thái.'
  return ''
}
function prepareChange(user: AdminUser) {
  if (actionReason(user)) return
  state.mutationError = null
  confirmation.value = { id: user.id, displayName: user.displayName, email: user.email, status: user.status === 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE' }
}
function userActions(user: AdminUser): MenuItem[] {
  return [
    { label: 'Chi tiết', icon: 'pi pi-eye', command: () => { selectedId.value = user.id } },
    { separator: true },
    { label: user.role === 'ADMIN' ? 'Tài khoản được bảo vệ' : user.status === 'ACTIVE' ? 'Khóa tài khoản' : 'Mở khóa tài khoản',
      icon: user.status === 'ACTIVE' ? 'pi pi-lock' : 'pi pi-lock-open', disabled: !!actionReason(user),
      class: user.status === 'ACTIVE' ? 'danger-menu-item' : '', command: () => prepareChange(user) }
  ]
}
function closeConfirmation() { if (!state.mutating) confirmation.value = null }
async function confirmChange() {
  const target = confirmation.value
  if (!target || state.mutating) return
  if (await state.changeStatus(target.id, target.status)) {
    notice.value = target.status === 'SUSPENDED' ? 'Đã khóa tài khoản.' : 'Đã mở khóa tài khoản.'
    confirmation.value = null
  }
}
onMounted(() => state.load())
</script>

