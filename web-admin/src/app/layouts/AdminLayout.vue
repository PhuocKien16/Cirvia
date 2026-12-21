<template>
  <div class="admin-layout" :class="{ 'navigation-collapsed': collapsed }">
    <a class="skip-link" href="#main-content">Đến nội dung chính</a>
    <div class="desktop-navigation" :inert="signingOut"><AdminSidebar :collapsed="collapsed" @toggle="collapsed = !collapsed" /></div>
    <Drawer v-model:visible="drawerOpen" position="left" header="Điều hướng" class="navigation-drawer" :style="{ width: '18rem' }">
      <AdminSidebar mobile @navigate="drawerOpen = false" />
    </Drawer>
    <div class="workspace">
      <NavBar :menu-expanded="compact ? drawerOpen : !collapsed" :menu-controls="compact ? 'mobile-admin-navigation' : 'admin-navigation'" @toggle-navigation="toggleNavigation" @logout-start="signingOut = true; drawerOpen = false" />
      <div v-if="signingOut" class="logout-progress" role="status"><i class="pi pi-spin pi-spinner" aria-hidden="true" /> Đang đăng xuất an toàn…</div>
      <main v-else id="main-content" class="main-content" tabindex="-1"><router-view /></main>
    </div>
  </div>
</template>
<script setup lang="ts">
import { defineAsyncComponent, onBeforeUnmount, onMounted, ref } from 'vue'
import NavBar from '@/shared/components/NavBar.vue'
import AdminSidebar from '@/shared/components/AdminSidebar.vue'
const Drawer = defineAsyncComponent(() => import('primevue/drawer'))
const signingOut = ref(false), collapsed = ref(false), drawerOpen = ref(false), compact = ref(false)
let media: MediaQueryList | undefined
function syncViewport() { compact.value = media?.matches ?? false; if (!compact.value) drawerOpen.value = false }
function toggleNavigation() { if (compact.value) drawerOpen.value = !drawerOpen.value; else collapsed.value = !collapsed.value }
onMounted(() => { media = window.matchMedia('(max-width: 1023px)'); syncViewport(); media.addEventListener('change', syncViewport) })
onBeforeUnmount(() => media?.removeEventListener('change', syncViewport))
</script>
