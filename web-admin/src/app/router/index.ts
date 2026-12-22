import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '../stores/auth'
import { sanitizeInternalRedirect } from '@/core/http/session-events'
import LoginView from '@/features/auth/presentation/views/LoginView.vue'
import AdminLayout from '../layouts/AdminLayout.vue'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    {
      path: '/login',
      name: 'login',
      component: LoginView,
      meta: { requiresAuth: false }
    },
    {
      path: '/',
      component: AdminLayout,
      meta: { requiresAuth: true, requiresAdmin: true },
      children: [
        {
          path: '',
          redirect: '/dashboard'
        },
        {
          path: 'dashboard',
          name: 'dashboard',
          component: () => import('@/features/dashboard/presentation/views/DashboardView.vue')
        },
        {
          path: 'users',
          name: 'users',
          component: () => import('@/features/users/presentation/views/UsersView.vue')
        },
        {
          path: 'posts',
          name: 'posts',
          component: () => import('@/features/posts/presentation/views/PostsView.vue')
        },
        {
          path: 'comments',
          name: 'comments',
          component: () => import('@/features/comments/presentation/views/CommentsView.vue')
        },
        {
          path: 'reports',
          name: 'reports',
          component: () => import('@/features/reports/presentation/views/ReportsView.vue')
        },
        {
          path: 'appeals',
          name: 'appeals',
          component: () => import('@/features/appeals/presentation/views/AppealsView.vue')
        },
        {
          path: 'moderation',
          name: 'moderation',
          component: () => import('@/features/moderation/presentation/views/ModerationView.vue')
        },
        {
          path: 'audit',
          name: 'audit',
          component: () => import('@/features/audit/presentation/views/AuditView.vue')
        }
      ]
    },
    {
      path: '/:pathMatch(.*)*',
      redirect: '/dashboard'
    }
  ]
})

router.beforeEach(async (to, _from, next) => {
  const authStore = useAuthStore()

  // On first entry or page refresh, verify session against backend /auth/me
  if (!authStore.isInitialized && authStore.token) {
    await authStore.verifySession()
  }

  const requiresAuth = to.matched.some((record) => record.meta.requiresAuth)
  const requiresAdmin = to.matched.some((record) => record.meta.requiresAdmin)

  if (requiresAuth && !authStore.isAuthenticated) {
    const safeRedirect = sanitizeInternalRedirect(to.fullPath)
    next(
      safeRedirect && safeRedirect !== '/dashboard'
        ? { name: 'login', query: { redirect: safeRedirect } }
        : { name: 'login' }
    )
  } else if (requiresAdmin && !authStore.isAdmin) {
    await authStore.logout()
    next({ name: 'login' })
  } else if (to.name === 'login' && authStore.isAuthenticated && authStore.isAdmin) {
    const safeRedirect = sanitizeInternalRedirect(to.query.redirect)
    next(safeRedirect || { name: 'dashboard' })
  } else {
    next()
  }
})

export default router
