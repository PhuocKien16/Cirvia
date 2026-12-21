<template>
  <aside :id="mobile ? 'mobile-admin-navigation' : 'admin-navigation'" class="sidebar" :class="{ 'sidebar-collapsed': collapsed, 'sidebar-mobile': mobile }" aria-label="Điều hướng quản trị">
    <router-link to="/dashboard" class="sidebar-brand" aria-label="Cirvia Admin — Tổng quan" @click="$emit('navigate')">
      <img :src="logo" alt="" /><span v-if="!collapsed" class="sidebar-wordmark">irvia<small>QUẢN TRỊ</small></span>
    </router-link>
    <nav class="sidebar-nav">
      <div v-for="group in groups" :key="group.label" class="nav-group">
        <p v-if="group.label" class="nav-group-label" :class="{ 'sr-only': collapsed }">{{ group.label }}</p>
        <router-link v-for="item in group.items" :key="item.path" :to="item.path" class="nav-item" active-class="active" :title="collapsed ? item.label : undefined" @click="$emit('navigate')">
          <i :class="['pi', item.icon]" aria-hidden="true" /><span :class="{ 'sr-only': collapsed }">{{ item.label }}</span>
        </router-link>
      </div>
      <div class="nav-group future-navigation">
        <p class="nav-group-label" :class="{ 'sr-only': collapsed }">Sắp ra mắt</p>
        <span v-for="item in future" :key="item.label" class="nav-item disabled" aria-disabled="true" :title="`${item.label} — Sắp triển khai`"><i :class="['pi', item.icon]" aria-hidden="true" /><span :class="{ 'sr-only': collapsed }">{{ item.label }}</span><i v-if="!collapsed" class="pi pi-lock nav-lock" aria-hidden="true" /></span>
      </div>
    </nav>
    <div class="sidebar-bottom">
      <p v-if="!collapsed" class="sidebar-footer"><span class="sidebar-security-icon"><i class="pi pi-shield" aria-hidden="true" /></span><span>Không gian quản trị<small>Truy cập được phân quyền</small></span></p>
      <button v-if="!mobile" class="sidebar-collapse" :aria-label="collapsed ? 'Mở rộng thanh điều hướng' : 'Thu gọn thanh điều hướng'" :title="collapsed ? 'Mở rộng thanh điều hướng' : undefined" :aria-expanded="!collapsed" @click="$emit('toggle')"><i :class="['pi', collapsed ? 'pi-angle-double-right' : 'pi-angle-double-left']" aria-hidden="true" /><span v-if="!collapsed">Thu gọn thanh bên</span></button>
    </div>
  </aside>
</template>
<script setup lang="ts">
import logo from '@/shared/assets/cirvia_logo.png'
defineProps<{ collapsed?: boolean; mobile?: boolean }>()
defineEmits<{ toggle: []; navigate: [] }>()
const groups = [
  { label: '', items: [{ path: '/dashboard', label: 'Tổng quan', icon: 'pi-chart-bar' }] },
  { label: 'Quản lý cộng đồng', items: [{ path: '/users', label: 'Người dùng', icon: 'pi-users' }, { path: '/posts', label: 'Bài viết', icon: 'pi-file' }, { path: '/comments', label: 'Bình luận', icon: 'pi-comments' }] },
  { label: 'Kiểm duyệt', items: [{ path: '/reports', label: 'Báo cáo vi phạm', icon: 'pi-flag' }, { path: '/moderation', label: 'Kiểm duyệt AI', icon: 'pi-shield' }, { path: '/appeals', label: 'Khiếu nại', icon: 'pi-inbox' }] }
]
const future = [{ label: 'Nhật ký hệ thống', icon: 'pi-history' }]
</script>
