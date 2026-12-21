<template>
  <header class="navbar">
    <div class="topbar-location">
      <Button icon="pi pi-bars" text severity="secondary" rounded :disabled="busy" aria-label="Bật/tắt điều hướng" :aria-expanded="menuExpanded" :aria-controls="menuControls" @click="$emit('toggleNavigation')" />
      <nav class="topbar-breadcrumb" aria-label="Đường dẫn" :inert="busy"><router-link to="/dashboard" class="breadcrumb-home" aria-label="Tổng quan"><i class="pi pi-home" aria-hidden="true" /></router-link><i class="pi pi-angle-right breadcrumb-divider" aria-hidden="true" /><span aria-current="page">{{ pageName }}</span></nav>
    </div>
    <div class="nav-actions">
      <span class="workspace-label"><i class="pi pi-shield" aria-hidden="true" />Không gian quản trị</span>
      <span class="topbar-divider" aria-hidden="true" />
      <Button class="admin-menu-button" text severity="secondary" :disabled="busy" aria-label="Mở menu tài khoản quản trị" aria-haspopup="menu" aria-controls="admin-account-menu" @click="accountMenu?.toggle($event)"><UserAvatar v-if="user" :user="user" /><span class="admin-identity"><strong>{{ user?.displayName }}</strong><small>Quản trị viên</small></span><i class="pi pi-angle-down" aria-hidden="true" /></Button>
      <Menu id="admin-account-menu" ref="accountMenu" :model="menuItems" popup />
    </div>
  </header>
</template>
<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Menu from 'primevue/menu'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import { useAuth } from '@/features/auth/application/use-auth'
import { useAdminUsers } from '@/features/users/application/use-admin-users'
defineProps<{ menuExpanded: boolean; menuControls: string }>()
const emit = defineEmits<{ logoutStart: []; toggleNavigation: [] }>()
const router = useRouter(), route = useRoute(), { user, logout } = useAuth(), users = useAdminUsers()
const busy = ref(false)
const accountMenu = ref<InstanceType<typeof Menu> | null>(null)
const pageNames: Record<string, string> = { dashboard: 'Tổng quan', users: 'Người dùng', posts: 'Bài viết', comments: 'Bình luận', reports: 'Báo cáo vi phạm', moderation: 'Kiểm duyệt AI' }
const pageName = computed(() => pageNames[String(route.name)] || 'Cirvia Admin')
const menuItems = computed(() => [{ label: 'Đăng xuất', icon: 'pi pi-sign-out', disabled: busy.value, command: onLogout }])
async function onLogout() {
  if (busy.value) return
  busy.value = true
  emit('logoutStart')
  users.clear()
  await logout()
  await router.replace('/login')
}
</script>

