<template>
  <div class="dashboard-page">
    <div class="welcome-banner">
      <h2>Bảng điều khiển Quản trị viên</h2>
      <p>Chào mừng, <strong>{{ user?.displayName }}</strong> ({{ user?.email }}) — Quyền: <span class="badge-role">{{ user?.role }}</span></p>
    </div>

    <!-- Health Status Widget -->
    <div class="card health-card">
      <div class="card-header">
        <h3>Trạng thái Kết nối Hệ thống</h3>
        <button @click="fetchHealth" class="btn-refresh">Làm mới</button>
      </div>
      <div class="health-body">
        <div class="health-item">
          <span>Backend REST API:</span>
          <span :class="['status-indicator', healthState.status === 'UP' ? 'online' : 'checking']">
            {{ healthState.status || 'Đang kiểm tra...' }}
          </span>
        </div>
        <div class="health-item">
          <span>Ứng dụng:</span>
          <strong>{{ healthState.application || 'Cirvia' }}</strong>
        </div>
        <div class="health-item">
          <span>Chế độ dữ liệu:</span>
          <span class="mode-badge">{{ currentMode }}</span>
        </div>
      </div>
    </div>

    <!-- Architecture Module Overview -->
    <div class="module-grid">
      <div class="card module-card">
        <h4>Quản lý Người dùng</h4>
        <p>Kiểm soát tài khoản, trạng thái ACTIVE/SUSPENDED, lịch sử xử lý vi phạm.</p>
      </div>
      <div class="card module-card">
        <h4>Kiểm duyệt Nội dung</h4>
        <p>Hồ sơ vi phạm bài viết, bình luận, phát hiện quy tắc và phân tích AI nền.</p>
      </div>
      <div class="card module-card">
        <h4>Báo cáo & Khiếu nại</h4>
        <p>Tiếp nhận và giải quyết khiếu nại của người dùng đối với các quyết định kỷ luật.</p>
      </div>
      <div class="card module-card">
        <h4>Nhật ký Hệ thống (Audit)</h4>
        <p>Lưu vết toàn bộ thao tác quản trị, chống che giấu và sai lệch dữ liệu.</p>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useAuth } from '@/features/auth/application/use-auth'
import { env } from '@/core/config/env'

const { user, checkHealth } = useAuth()
const currentMode = env.dataMode.toUpperCase()

const healthState = ref<{ status: string; application: string }>({
  status: 'PENDING',
  application: 'Cirvia'
})

async function fetchHealth() {
  try {
    const res = await checkHealth()
    healthState.value = res
  } catch {
    healthState.value = { status: 'DOWN', application: 'Cirvia' }
  }
}

onMounted(() => {
  fetchHealth()
})
</script>

<style scoped>
.dashboard-page {
  display: flex;
  flex-direction: column;
  gap: 1.5rem;
}

.welcome-banner {
  background: #ffffff;
  padding: 1.5rem;
  border-radius: 8px;
  border: 1px solid #e2e8f0;
}

.welcome-banner h2 {
  font-size: 1.5rem;
  color: #0f172a;
}

.welcome-banner p {
  color: #64748b;
  margin-top: 0.25rem;
}

.badge-role {
  background-color: #0284c7;
  color: #ffffff;
  padding: 0.125rem 0.5rem;
  border-radius: 9999px;
  font-size: 0.75rem;
  font-weight: 600;
}

.card {
  background: #ffffff;
  border: 1px solid #e2e8f0;
  border-radius: 8px;
  padding: 1.25rem;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  border-bottom: 1px solid #f1f5f9;
  padding-bottom: 0.75rem;
  margin-bottom: 1rem;
}

.card-header h3 {
  font-size: 1.1rem;
  color: #1e293b;
}

.btn-refresh {
  background: #f1f5f9;
  border: 1px solid #cbd5e1;
  padding: 0.375rem 0.75rem;
  border-radius: 4px;
  font-size: 0.8125rem;
  cursor: pointer;
}

.btn-refresh:hover {
  background: #e2e8f0;
}

.health-body {
  display: flex;
  gap: 2rem;
  flex-wrap: wrap;
}

.health-item {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  font-size: 0.9375rem;
}

.status-indicator {
  font-weight: 600;
  padding: 0.125rem 0.5rem;
  border-radius: 4px;
  font-size: 0.8125rem;
}

.status-indicator.online {
  background-color: #dcfce7;
  color: #166534;
}

.status-indicator.checking {
  background-color: #fef9c3;
  color: #854d0e;
}

.mode-badge {
  background-color: #e0e7ff;
  color: #3730a3;
  padding: 0.125rem 0.5rem;
  border-radius: 4px;
  font-size: 0.8125rem;
  font-weight: 600;
}

.module-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
  gap: 1.25rem;
}

.module-card h4 {
  font-size: 1rem;
  color: #0f172a;
  margin-bottom: 0.5rem;
}

.module-card p {
  color: #64748b;
  font-size: 0.875rem;
  line-height: 1.4;
}
</style>

