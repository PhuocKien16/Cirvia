<template>
  <div class="admin-layout">
    <NavBar />
    <div class="layout-body">
      <aside class="sidebar">
        <nav class="sidebar-nav">
          <router-link to="/dashboard" class="nav-item" active-class="active">
            Bảng điều khiển
          </router-link>
          <div class="nav-divider">Quản trị</div>
          <span class="nav-item disabled">Người dùng (Giai đoạn A)</span>
          <span class="nav-item disabled">Bài viết (Giai đoạn A)</span>
          <span class="nav-item disabled">Kiểm duyệt (Giai đoạn A)</span>
          <span class="nav-item disabled">Khiếu nại (Giai đoạn A)</span>
          <span class="nav-item disabled">Audit Logs (Giai đoạn A)</span>
        </nav>
      </aside>
      <main class="main-content">
        <router-view />
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import NavBar from '@/shared/components/NavBar.vue'
</script>

<style scoped>
.admin-layout {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
}

.layout-body {
  display: flex;
  flex: 1;
}

.sidebar {
  width: 240px;
  background-color: #1e293b;
  color: #f8fafc;
  padding: 1.5rem 0;
  border-right: 1px solid #334155;
}

.sidebar-nav {
  display: flex;
  flex-direction: column;
}

.nav-item {
  display: block;
  padding: 0.75rem 1.5rem;
  color: #cbd5e1;
  text-decoration: none;
  font-size: 0.875rem;
  transition: all 0.15s ease-in-out;
}

.nav-item:hover:not(.disabled) {
  background-color: #334155;
  color: #ffffff;
}

.nav-item.active {
  background-color: #0284c7;
  color: #ffffff;
  font-weight: 600;
}

.nav-item.disabled {
  color: #64748b;
  cursor: not-allowed;
  font-size: 0.8125rem;
}

.nav-divider {
  padding: 0.75rem 1.5rem 0.25rem;
  font-size: 0.6875rem;
  text-transform: uppercase;
  color: #94a3b8;
  font-weight: 700;
  letter-spacing: 0.05em;
}

.main-content {
  flex: 1;
  padding: 2rem;
  background-color: #f8fafc;
}
</style>

