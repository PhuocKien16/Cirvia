<template>
  <header class="navbar">
    <div class="nav-brand">
      <h1>Cirvia Admin</h1>
    </div>
    <div class="nav-actions">
      <span class="user-greeting">{{ user?.displayName }} ({{ user?.role }})</span>
      <button @click="onLogout" class="btn-logout">Đăng xuất</button>
    </div>
  </header>
</template>

<script setup lang="ts">
import { useRouter } from 'vue-router'
import { useAuth } from '@/features/auth/application/use-auth'

const router = useRouter()
const { user, logout } = useAuth()

async function onLogout() {
  await logout()
  router.push('/login')
}
</script>

<style scoped>
.navbar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background-color: #0f172a;
  color: #f8fafc;
  padding: 0.875rem 2rem;
  border-bottom: 1px solid #334155;
}

.nav-brand h1 {
  font-size: 1.25rem;
  font-weight: 700;
  color: #38bdf8;
}

.nav-actions {
  display: flex;
  align-items: center;
  gap: 1rem;
}

.user-greeting {
  font-size: 0.875rem;
  color: #cbd5e1;
}

.btn-logout {
  background-color: #ef4444;
  color: #ffffff;
  border: none;
  padding: 0.375rem 0.875rem;
  border-radius: 4px;
  font-size: 0.8125rem;
  font-weight: 500;
  cursor: pointer;
}

.btn-logout:hover {
  background-color: #dc2626;
}
</style>

