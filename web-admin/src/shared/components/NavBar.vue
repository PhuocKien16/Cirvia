<template>
  <header class="navbar">
    <div class="topbar-location">
      <button
        type="button"
        class="topbar-icon-btn"
        :disabled="busy"
        aria-label="Bật/tắt điều hướng"
        v-tooltip.bottom="'Bật/tắt thanh điều hướng'"
        :aria-expanded="menuExpanded"
        :aria-controls="menuControls"
        @click="$emit('toggleNavigation')"
      >
        <AdminIcon name="menu" :size="19" />
      </button>

      <nav class="topbar-breadcrumb" aria-label="Đường dẫn trang" :inert="busy">
        <router-link to="/dashboard" class="breadcrumb-home" aria-label="Tổng quan">
          <AdminIcon name="home" :size="15" />
          <span>Cirvia</span>
        </router-link>
        <template v-if="pageContext.group">
          <AdminIcon name="chevron-right" :size="14" />
          <span class="breadcrumb-group">{{ pageContext.group }}</span>
        </template>
        <AdminIcon name="chevron-right" :size="14" />
        <span class="breadcrumb-current" aria-current="page">{{ pageContext.title }}</span>
      </nav>
    </div>

    <div class="nav-actions">
      <div
        class="health-pill"
        :class="{
          'is-healthy': backendHealth === 'healthy',
          'is-offline': backendHealth === 'offline'
        }"
        role="status"
        :title="healthTitle"
      >
        <span class="health-pill-dot" aria-hidden="true" />
        <span class="health-pill-text">{{ healthLabel }}</span>
      </div>

      <button
        type="button"
        class="topbar-icon-btn"
        :disabled="busy"
        :aria-label="pendingAriaLabel"
        v-tooltip.bottom="pendingAriaLabel"
        @click="pendingMenu?.toggle($event)"
      >
        <AdminIcon name="bell" :size="18" />
        <span v-if="totalPendingTasks > 0" class="topbar-icon-badge">
          {{ totalPendingTasks > 99 ? '99+' : totalPendingTasks }}
        </span>
      </button>
      <Menu id="admin-pending-menu" ref="pendingMenu" :model="pendingMenuItems" popup />

      <button
        type="button"
        class="topbar-icon-btn"
        :disabled="busy"
        :aria-label="isDark ? 'Chuyển sang giao diện sáng' : 'Chuyển sang giao diện tối'"
        v-tooltip.bottom="isDark ? 'Chế độ sáng' : 'Chế độ tối'"
        @click="toggleTheme"
      >
        <AdminIcon :name="isDark ? 'sun' : 'moon'" :size="18" />
      </button>

      <span class="topbar-divider" aria-hidden="true" />

      <button
        type="button"
        class="admin-menu-trigger"
        :disabled="busy"
        aria-label="Mở menu tài khoản quản trị"
        aria-haspopup="menu"
        aria-controls="admin-account-menu"
        @click="accountMenu?.toggle($event)"
      >
        <UserAvatar v-if="user" :user="user" />
        <span class="admin-identity">
          <strong>{{ user?.displayName || 'Quản trị viên' }}</strong>
          <small>{{ user?.email || 'Quyền ADMIN' }}</small>
        </span>
        <AdminIcon name="chevron-down" :size="15" />
      </button>
      <Menu id="admin-account-menu" ref="accountMenu" :model="accountMenuItems" popup />
    </div>
  </header>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import Menu from 'primevue/menu'
import type { MenuItem } from 'primevue/menuitem'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { useAuth } from '@/features/auth/application/use-auth'
import { useAdminUsers } from '@/features/users/application/use-admin-users'
import { useAdminTheme } from '@/shared/application/use-theme'
import { useAdminOverviewBadges } from '@/shared/application/use-admin-overview-badges'

defineProps<{ menuExpanded: boolean; menuControls: string }>()
const emit = defineEmits<{ logoutStart: []; toggleNavigation: [] }>()

const router = useRouter()
const route = useRoute()
const { user, logout } = useAuth()
const users = useAdminUsers()
const { isDark, toggleTheme } = useAdminTheme()
const {
  backendHealth,
  pendingReports,
  pendingAppeals,
  needsReviewModeration,
  failedModeration,
  totalPendingTasks,
  refreshOverview
} = useAdminOverviewBadges()

const busy = ref(false)
const accountMenu = ref<InstanceType<typeof Menu> | null>(null)
const pendingMenu = ref<InstanceType<typeof Menu> | null>(null)

const PAGE_METADATA: Record<string, { group: string; title: string }> = {
  dashboard: { group: 'Tổng quan', title: 'Bảng điều khiển cộng đồng' },
  users: { group: 'Quản lý cộng đồng', title: 'Người dùng' },
  posts: { group: 'Quản lý cộng đồng', title: 'Bài viết' },
  comments: { group: 'Quản lý cộng đồng', title: 'Bình luận' },
  reports: { group: 'Kiểm duyệt', title: 'Báo cáo vi phạm' },
  moderation: { group: 'Kiểm duyệt', title: 'Trung tâm kiểm duyệt AI' },
  appeals: { group: 'Kiểm duyệt', title: 'Khiếu nại người dùng' },
  audit: { group: 'Hệ thống', title: 'Nhật ký hệ thống' }
}

const pageContext = computed(() => {
  return (
    PAGE_METADATA[String(route.name)] || {
      group: 'Quản trị',
      title: 'Cirvia Admin 2.0'
    }
  )
})

const healthLabel = computed(() => {
  if (backendHealth.value === 'healthy') return 'API ổn định'
  if (backendHealth.value === 'offline') return 'Mất kết nối API'
  return 'Đang kiểm tra API'
})

const healthTitle = computed(() => {
  if (backendHealth.value === 'healthy') {
    return 'Kết nối trực tiếp tới máy chủ Spring Boot ổn định (/api/v1/health)'
  }
  if (backendHealth.value === 'offline') {
    return 'Không nhận được phản hồi từ /api/v1/health'
  }
  return 'Đang kiểm tra trạng thái kết nối Backend'
})

const pendingAriaLabel = computed(() =>
  totalPendingTasks.value > 0
    ? `Công việc chờ xử lý (${totalPendingTasks.value})`
    : 'Không có công việc tồn đọng'
)

const pendingMenuItems = computed<MenuItem[]>(() => [
  {
    label: `Báo cáo chờ xử lý (${pendingReports.value ?? '—'})`,
    icon: 'pi pi-flag',
    command: () => router.push({ path: '/reports', query: { state: 'PENDING' } })
  },
  {
    label: `Khiếu nại chờ xử lý (${pendingAppeals.value ?? '—'})`,
    icon: 'pi pi-inbox',
    command: () => router.push({ path: '/appeals', query: { status: 'SUBMITTED' } })
  },
  {
    label: `Nội dung AI cần xem xét (${needsReviewModeration.value ?? '—'})`,
    icon: 'pi pi-shield',
    command: () =>
      router.push({
        path: '/moderation',
        query: { tab: 'history', recommendedAction: 'REVIEW' }
      })
  },
  {
    label: `Lỗi phân tích AI (${failedModeration.value ?? '—'})`,
    icon: 'pi pi-exclamation-triangle',
    command: () =>
      router.push({
        path: '/moderation',
        query: { tab: 'queue', jobStatus: 'FAILED' }
      })
  },
  { separator: true },
  {
    label: 'Làm mới số liệu tồn đọng',
    icon: 'pi pi-refresh',
    command: () => {
      void refreshOverview()
    }
  }
])

const accountMenuItems = computed<MenuItem[]>(() => [
  {
    label: user.value?.displayName || 'Tài khoản quản trị',
    items: [
      {
        label: isDark.value ? 'Chuyển sang giao diện sáng' : 'Chuyển sang giao diện tối',
        icon: isDark.value ? 'pi pi-sun' : 'pi pi-moon',
        command: () => toggleTheme()
      },
      {
        label: 'Nhật ký hệ thống',
        icon: 'pi pi-history',
        command: () => router.push('/audit')
      },
      { separator: true },
      {
        label: 'Đăng xuất an toàn',
        icon: 'pi pi-sign-out',
        class: 'danger-menu-item',
        disabled: busy.value,
        command: onLogout
      }
    ]
  }
])

async function onLogout() {
  if (busy.value) return
  busy.value = true
  emit('logoutStart')
  users.clear()
  await logout()
  await router.replace('/login')
}
</script>
