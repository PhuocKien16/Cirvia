<template>
  <div class="admin-layout" :class="{ 'navigation-collapsed': collapsed }">
    <a class="skip-link" href="#main-content">Đến nội dung chính</a>
    <div class="desktop-navigation" :inert="signingOut">
      <AdminSidebar :collapsed="collapsed" @toggle="toggleDesktopCollapsed" />
    </div>
    <Drawer
      v-model:visible="drawerOpen"
      position="left"
      header="Điều hướng quản trị"
      class="navigation-drawer"
      :style="{ width: '18rem' }"
    >
      <AdminSidebar mobile @navigate="drawerOpen = false" />
    </Drawer>
    <div class="workspace">
      <NavBar
        :menu-expanded="compact ? drawerOpen : !collapsed"
        :menu-controls="compact ? 'mobile-admin-navigation' : 'admin-navigation'"
        @toggle-navigation="toggleNavigation"
        @logout-start="onLogoutStart"
      />
      <div v-if="signingOut" class="logout-progress" role="status">
        <i class="pi pi-spin pi-spinner" aria-hidden="true" /> Đang đăng xuất an toàn…
      </div>
      <main v-else id="main-content" class="main-content" tabindex="-1">
        <router-view />
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { defineAsyncComponent, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import NavBar from '@/shared/components/NavBar.vue'
import AdminSidebar from '@/shared/components/AdminSidebar.vue'
import { useAuthStore } from '@/app/stores/auth'
import { useAdminOverviewBadges } from '@/shared/application/use-admin-overview-badges'
import { sanitizeInternalRedirect } from '@/core/http/session-events'

const Drawer = defineAsyncComponent(() => import('primevue/drawer'))

const SIDEBAR_PREF_KEY = 'cirvia_admin_sidebar_collapsed'

const authStore = useAuthStore()
const router = useRouter()
const route = useRoute()
const { refreshOverview } = useAdminOverviewBadges()

const signingOut = ref(false)
const collapsed = ref(localStorage.getItem(SIDEBAR_PREF_KEY) === '1')
const drawerOpen = ref(false)
const compact = ref(false)
let media: MediaQueryList | undefined

function syncViewport() {
  compact.value = media?.matches ?? false
  if (!compact.value) drawerOpen.value = false
}

function toggleDesktopCollapsed() {
  collapsed.value = !collapsed.value
  try {
    localStorage.setItem(SIDEBAR_PREF_KEY, collapsed.value ? '1' : '0')
  } catch {
    // Ignore storage errors
  }
}

function toggleNavigation() {
  if (compact.value) {
    drawerOpen.value = !drawerOpen.value
  } else {
    toggleDesktopCollapsed()
  }
}

function onLogoutStart() {
  signingOut.value = true
  drawerOpen.value = false
}

// Redirect cleanly to login when an active session is invalidated mid-flight by a 401/expired response
watch(
  () => authStore.isAuthenticated,
  (authenticated) => {
    if (!authenticated && !signingOut.value && route.name !== 'login') {
      const safeTarget = sanitizeInternalRedirect(route.fullPath)
      void router.replace(
        safeTarget ? { name: 'login', query: { redirect: safeTarget } } : { name: 'login' }
      )
    }
  }
)

onMounted(() => {
  media = window.matchMedia('(max-width: 1023px)')
  syncViewport()
  media.addEventListener('change', syncViewport)
  void refreshOverview()
})

onBeforeUnmount(() => {
  media?.removeEventListener('change', syncViewport)
})
</script>
