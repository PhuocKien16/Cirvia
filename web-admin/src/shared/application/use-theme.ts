import { ref, computed } from 'vue'

export type AdminThemeMode = 'light' | 'dark'

const THEME_STORAGE_KEY = 'cirvia_admin_theme'

const currentTheme = ref<AdminThemeMode>('light')
let initialized = false

function applyDomTheme(mode: AdminThemeMode) {
  if (typeof document === 'undefined') return
  const root = document.documentElement
  if (mode === 'dark') {
    root.classList.add('dark-theme')
    root.style.colorScheme = 'dark'
  } else {
    root.classList.remove('dark-theme')
    root.style.colorScheme = 'light'
  }
}

export function initAdminTheme(): AdminThemeMode {
  if (initialized) return currentTheme.value
  initialized = true
  let initial: AdminThemeMode = 'light'
  try {
    const saved = localStorage.getItem(THEME_STORAGE_KEY)
    if (saved === 'dark' || saved === 'light') {
      initial = saved
    } else if (
      typeof window !== 'undefined' &&
      typeof window.matchMedia === 'function' &&
      window.matchMedia('(prefers-color-scheme: dark)').matches
    ) {
      initial = 'light' // Default to clean Cirvia light SaaS workspace unless explicitly toggled
    }
  } catch {
    initial = 'light'
  }
  currentTheme.value = initial
  applyDomTheme(initial)
  return initial
}

export function useAdminTheme() {
  if (!initialized) {
    initAdminTheme()
  }

  const isDark = computed(() => currentTheme.value === 'dark')

  function setTheme(mode: AdminThemeMode) {
    currentTheme.value = mode
    applyDomTheme(mode)
    try {
      localStorage.setItem(THEME_STORAGE_KEY, mode)
    } catch {
      // Ignore storage quota errors
    }
  }

  function toggleTheme() {
    setTheme(currentTheme.value === 'dark' ? 'light' : 'dark')
  }

  return {
    theme: currentTheme,
    isDark,
    setTheme,
    toggleTheme
  }
}
