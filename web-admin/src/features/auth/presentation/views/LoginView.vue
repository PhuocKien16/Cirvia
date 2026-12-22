<template>
  <div class="login-shell">
    <div class="login-topbar">
      <div class="login-brand-pill">
        <img :src="logo" alt="Cirvia" />
        <span>Cirvia Admin 2.0</span>
      </div>
      <button
        type="button"
        class="topbar-icon-btn"
        :aria-label="isDark ? 'Chuyển sang giao diện sáng' : 'Chuyển sang giao diện tối'"
        @click="toggleTheme"
      >
        <AdminIcon :name="isDark ? 'sun' : 'moon'" :size="18" />
      </button>
    </div>

    <main class="login-main">
      <div class="login-card surface">
        <div class="login-header">
          <div class="login-logo-box">
            <img :src="logo" alt="" />
          </div>
          <div>
            <p class="eyebrow">Cổng điều hành hệ thống</p>
            <h1>Đăng nhập Quản trị</h1>
            <p class="supporting">
              Quản lý người dùng, nội dung cộng đồng, kiểm duyệt AI, khiếu nại và nhật ký hệ thống Cirvia.
            </p>
          </div>
        </div>

        <div v-if="sessionNotice && !errorMessage" class="notice-banner" role="status">
          <AdminIcon name="clock" :size="17" />
          <span>{{ sessionNotice }}</span>
        </div>

        <div v-if="errorMessage" class="error-banner" role="alert">
          <AdminIcon name="alert" :size="17" />
          <span>{{ errorMessage }}</span>
        </div>

        <form class="login-form" @submit.prevent="handleLogin">
          <div class="field">
            <label for="email">Email Quản trị viên</label>
            <InputText
              id="email"
              v-model.trim="email"
              type="email"
              required
              autocomplete="username"
              placeholder="admin@cirvia.vn"
            />
          </div>

          <div class="field">
            <label for="password">Mật khẩu</label>
            <InputText
              id="password"
              v-model="password"
              type="password"
              required
              autocomplete="current-password"
              placeholder="••••••••••••"
            />
          </div>

          <Button
            type="submit"
            :loading="loading"
            :disabled="loading"
            class="login-submit"
            :label="loading ? 'Đang xác thực quyền ADMIN…' : 'Đăng nhập vào không gian quản trị'"
          />
        </form>

        <div class="login-security-note">
          <AdminIcon name="shield-check" :size="16" />
          <span>Phiên làm việc yêu cầu quyền <strong>ROLE_ADMIN</strong> được xác thực trực tiếp bởi máy chủ.</span>
        </div>

        <div v-if="env.dataMode === 'mock'" class="demo-hints">
          <p><strong>Chế độ Mock cục bộ đang bật:</strong></p>
          <p>Admin: <code>admin@cirvia.vn</code> / <code>Admin@Cirvia2026!</code></p>
        </div>
      </div>
    </main>
  </div>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import InputText from 'primevue/inputtext'
import Button from 'primevue/button'
import logo from '@/shared/assets/cirvia_logo.png'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { useAuth } from '@/features/auth/application/use-auth'
import { useAdminTheme } from '@/shared/application/use-theme'
import { sanitizeInternalRedirect } from '@/core/http/session-events'
import { env } from '@/core/config/env'

const router = useRouter()
const route = useRoute()
const { login, loading, errorMessage, sessionNotice } = useAuth()
const { isDark, toggleTheme } = useAdminTheme()

const email = ref('')
const password = ref('')

async function handleLogin() {
  if (loading.value) return
  const success = await login(email.value, password.value)
  if (success) {
    const redirectTarget = sanitizeInternalRedirect(route.query.redirect) || '/dashboard'
    await router.replace(redirectTarget)
  }
}
</script>

<style scoped>
.login-shell {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  background:
    radial-gradient(circle at 15% 15%, var(--primary-soft), transparent 36%),
    var(--bg-color);
}
.login-topbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 20px 28px;
}
.login-brand-pill {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  font-weight: 750;
  font-size: 16px;
  color: var(--text-color);
}
.login-brand-pill img {
  width: 30px;
  height: 32px;
  object-fit: contain;
}
.login-main {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px 16px 48px;
}
.login-card {
  width: 100%;
  max-width: 440px;
  padding: 32px 30px;
  display: flex;
  flex-direction: column;
  gap: 20px;
}
.login-header {
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.login-logo-box {
  width: 52px;
  height: 52px;
  border-radius: 14px;
  background: var(--primary-soft);
  border: 1px solid var(--primary-border);
  display: grid;
  place-items: center;
}
.login-logo-box img {
  width: 30px;
  height: 32px;
  object-fit: contain;
}
.login-header h1 {
  font-size: 24px;
  font-weight: 750;
  letter-spacing: -0.5px;
  margin-bottom: 6px;
}
.notice-banner,
.error-banner {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  padding: 12px 14px;
  border-radius: var(--radius-sm);
  font-size: 13px;
  line-height: 1.5;
}
.notice-banner {
  background: var(--warning-soft);
  color: var(--warning-ink);
  border: 1px solid color-mix(in srgb, var(--warning-color) 28%, transparent);
}
.error-banner {
  background: var(--danger-soft);
  color: var(--danger-ink);
  border: 1px solid color-mix(in srgb, var(--danger-color) 28%, transparent);
}
.login-form {
  display: flex;
  flex-direction: column;
  gap: 16px;
}
.login-submit {
  width: 100%;
  justify-content: center;
  padding-block: 11px;
  margin-top: 4px;
}
.login-security-note {
  display: flex;
  align-items: center;
  gap: 9px;
  padding-top: 14px;
  border-top: 1px solid var(--border-color);
  font-size: 12px;
  color: var(--text-muted);
}
.demo-hints {
  padding: 12px 14px;
  border-radius: var(--radius-sm);
  background: var(--surface-subtle);
  border: 1px solid var(--border-color);
  font-size: 12px;
  color: var(--text-muted);
}
</style>
