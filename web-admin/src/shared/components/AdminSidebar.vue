<template>
  <aside
    :id="mobile ? 'mobile-admin-navigation' : 'admin-navigation'"
    class="sidebar"
    :class="{ 'sidebar-collapsed': collapsed, 'sidebar-mobile': mobile }"
    aria-label="Điều hướng quản trị"
  >
    <router-link
      to="/dashboard"
      class="sidebar-brand"
      aria-label="Cirvia Admin — Tổng quan"
      @click="$emit('navigate')"
    >
      <img :src="logo" alt="Cirvia" />
      <span v-if="!collapsed" class="sidebar-wordmark">
        irvia
        <small>ADMIN 2.0</small>
      </span>
    </router-link>

    <nav class="sidebar-nav">
      <div v-for="group in groups" :key="group.label" class="nav-group">
        <p class="nav-group-label" :class="{ 'sr-only': collapsed }">{{ group.label }}</p>
        <router-link
          v-for="item in group.items"
          :key="item.path"
          :to="item.path"
          class="nav-item"
          active-class="active"
          v-tooltip.right="collapsed ? tooltipText(item) : undefined"
          :aria-label="item.label"
          @click="$emit('navigate')"
        >
          <AdminIcon :name="item.icon" :size="19" />
          <span class="nav-item-label" :class="{ 'sr-only': collapsed }">{{ item.label }}</span>
          <span
            v-if="!collapsed && item.badge && item.badge > 0"
            class="nav-badge"
            :class="item.badgeTone ? `nav-badge-${item.badgeTone}` : ''"
            :aria-label="`${item.badge} mục chờ xử lý`"
          >
            {{ item.badge > 99 ? '99+' : item.badge }}
          </span>
          <span
            v-else-if="collapsed && item.badge && item.badge > 0"
            class="nav-collapsed-dot"
            aria-hidden="true"
          />
        </router-link>
      </div>
    </nav>

    <div class="sidebar-bottom">
      <div v-if="!collapsed" class="sidebar-footer">
        <span class="sidebar-security-icon">
          <AdminIcon name="shield-check" :size="17" />
        </span>
        <div>
          <strong>Không gian quản trị</strong>
          <small>Phân quyền ADMIN phía máy chủ</small>
        </div>
      </div>

      <button
        v-if="!mobile"
        type="button"
        class="sidebar-collapse"
        :aria-label="collapsed ? 'Mở rộng thanh điều hướng' : 'Thu gọn thanh điều hướng'"
        v-tooltip.right="collapsed ? 'Mở rộng thanh bên' : undefined"
        :aria-expanded="!collapsed"
        @click="$emit('toggle')"
      >
        <AdminIcon :name="collapsed ? 'panel-open' : 'panel-close'" :size="18" />
        <span v-if="!collapsed">Thu gọn thanh bên</span>
      </button>
    </div>
  </aside>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import logo from '@/shared/assets/cirvia_logo.png'
import AdminIcon, { type AdminIconName } from './AdminIcon.vue'
import { useAdminOverviewBadges } from '@/shared/application/use-admin-overview-badges'

defineProps<{ collapsed?: boolean; mobile?: boolean }>()
defineEmits<{ toggle: []; navigate: [] }>()

interface NavItemDef {
  path: string
  label: string
  icon: AdminIconName
  badge?: number | null
  badgeTone?: 'warn' | 'info'
}

const { pendingReports, pendingAppeals, needsReviewModeration } = useAdminOverviewBadges()

const groups = computed<Array<{ label: string; items: NavItemDef[] }>>(() => [
  {
    label: 'Tổng quan',
    items: [{ path: '/dashboard', label: 'Tổng quan', icon: 'dashboard' }]
  },
  {
    label: 'Quản lý cộng đồng',
    items: [
      { path: '/users', label: 'Người dùng', icon: 'users' },
      { path: '/posts', label: 'Bài viết', icon: 'posts' },
      { path: '/comments', label: 'Bình luận', icon: 'comments' }
    ]
  },
  {
    label: 'Kiểm duyệt',
    items: [
      {
        path: '/reports',
        label: 'Báo cáo vi phạm',
        icon: 'reports',
        badge: pendingReports.value,
        badgeTone: 'warn'
      },
      {
        path: '/moderation',
        label: 'Kiểm duyệt AI',
        icon: 'moderation',
        badge: needsReviewModeration.value,
        badgeTone: 'info'
      },
      {
        path: '/appeals',
        label: 'Khiếu nại',
        icon: 'appeals',
        badge: pendingAppeals.value,
        badgeTone: 'warn'
      }
    ]
  },
  {
    label: 'Hệ thống',
    items: [{ path: '/audit', label: 'Nhật ký hệ thống', icon: 'audit' }]
  }
])

function tooltipText(item: NavItemDef): string {
  if (item.badge && item.badge > 0) {
    return `${item.label} (${item.badge} chờ xử lý)`
  }
  return item.label
}
</script>
