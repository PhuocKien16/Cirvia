<template>
  <div class="login-container">
    <div class="login-card-wrapper">
      <div class="brand-header">
        <h1>Cirvia</h1>
        <p>Hệ thống Quản trị Cộng đồng & Kiểm duyệt AI</p>
      </div>

      <div class="login-card">
        <h2>Đăng nhập Quản trị</h2>

        <div v-if="errorMessage" class="error-banner">
          {{ errorMessage }}
        </div>

        <form @submit.prevent="handleLogin" class="login-form">
          <div class="form-group">
            <label for="email">Email Quản trị viên</label>
            <input
              id="email"
              v-model="email"
              type="email"
              required
              placeholder="admin@cirvia.vn"
              class="form-input"
            />
          </div>

          <div class="form-group">
            <label for="password">Mật khẩu</label>
            <input
              id="password"
              v-model="password"
              type="password"
              required
              placeholder="••••••••••••"
              class="form-input"
            />
          </div>

          <button
            type="submit"
            :disabled="loading"
            class="submit-button"
          >
            <span v-if="loading">Đang xác thực...</span>
            <span v-else>Đăng nhập</span>
          </button>
        </form>

        <div v-if="env.dataMode === 'mock'" class="demo-hints">
          <p><strong>Tài khoản mặc định:</strong></p>
          <p>Admin: <code>admin@cirvia.vn</code> / <code>Admin@Cirvia2026!</code></p>
          <p>User: <code>user@cirvia.vn</code> / <code>User@Cirvia2026!</code> (Bị từ chối quyền)</p>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from '@/features/auth/application/use-auth'
import { env } from '@/core/config/env'

const router = useRouter()
const { login, loading, errorMessage } = useAuth()

const email = ref('')
const password = ref('')

async function handleLogin() {
  if (loading.value) return
  const success = await login(email.value, password.value)
  if (success) {
    router.push('/dashboard')
  }
}
</script>

<style scoped>
.login-container {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 100vh;
  padding: 1.5rem;
  background: linear-gradient(135deg, #1e293b 0%, #0f172a 100%);
}

.login-card-wrapper {
  width: 100%;
  max-width: 420px;
}

.brand-header {
  text-align: center;
  margin-bottom: 2rem;
  color: #fff;
}

.brand-header h1 {
  font-size: 2.25rem;
  font-weight: 700;
  letter-spacing: -0.025em;
  color: #38bdf8;
}

.brand-header p {
  color: #94a3b8;
  font-size: 0.875rem;
  margin-top: 0.25rem;
}

.login-card {
  background: #ffffff;
  border-radius: 12px;
  padding: 2rem;
  box-shadow: 0 20px 25px -5px rgba(0, 0, 0, 0.2), 0 8px 10px -6px rgba(0, 0, 0, 0.2);
}

.login-card h2 {
  font-size: 1.25rem;
  font-weight: 600;
  color: #0f172a;
  margin-bottom: 1.25rem;
}

.error-banner {
  background-color: #fef2f2;
  border: 1px solid #f87171;
  color: #b91c1c;
  padding: 0.75rem;
  border-radius: 6px;
  font-size: 0.875rem;
  margin-bottom: 1rem;
}

.login-form {
  display: flex;
  flex-direction: column;
  gap: 1rem;
}

.form-group {
  display: flex;
  flex-direction: column;
  gap: 0.375rem;
}

.form-group label {
  font-size: 0.875rem;
  font-weight: 500;
  color: #334155;
}

.form-input {
  width: 100%;
  padding: 0.625rem 0.875rem;
  border: 1px solid #cbd5e1;
  border-radius: 6px;
  font-size: 0.95rem;
  outline: none;
  transition: border-color 0.15s ease-in-out;
}

.form-input:focus {
  border-color: #0284c7;
  box-shadow: 0 0 0 2px rgba(2, 132, 199, 0.2);
}

.submit-button {
  background-color: #0284c7;
  color: #ffffff;
  border: none;
  border-radius: 6px;
  padding: 0.75rem;
  font-weight: 600;
  font-size: 0.95rem;
  cursor: pointer;
  margin-top: 0.5rem;
  transition: background-color 0.15s ease-in-out;
}

.submit-button:hover:not(:disabled) {
  background-color: #0369a1;
}

.submit-button:disabled {
  opacity: 0.6;
  cursor: not-allowed;
}

.demo-hints {
  margin-top: 1.5rem;
  padding-top: 1rem;
  border-top: 1px solid #e2e8f0;
  font-size: 0.75rem;
  color: #64748b;
  line-height: 1.4;
}

.demo-hints code {
  background: #f1f5f9;
  padding: 0.125rem 0.375rem;
  border-radius: 4px;
  color: #0f172a;
}
</style>

