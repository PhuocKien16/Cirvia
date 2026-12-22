<template>
  <component
    :is="to ? 'router-link' : 'article'"
    :to="to"
    class="surface metric-card"
    :class="`metric-${tone || 'blue'}`"
  >
    <div class="metric-top">
      <span>{{ label }}</span>
      <span class="metric-icon">
        <AdminIcon v-if="resolvedIcon" :name="resolvedIcon" :size="18" />
        <i v-else :class="['pi', icon]" aria-hidden="true" />
      </span>
    </div>
    <Skeleton v-if="loading" height="2.2rem" width="5rem" />
    <strong v-else class="metric-value">{{ value?.toLocaleString('vi-VN') ?? '—' }}</strong>
    <p class="metric-note">
      <span><slot>{{ note }}</slot></span>
      <AdminIcon v-if="to" name="arrow-right" :size="14" />
    </p>
  </component>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import Skeleton from 'primevue/skeleton'
import AdminIcon, { type AdminIconName } from './AdminIcon.vue'

const props = defineProps<{
  label: string
  value?: number | null
  icon: AdminIconName | string
  note?: string
  loading?: boolean
  tone?: 'blue' | 'green' | 'slate' | 'amber' | 'red'
  to?: string | Record<string, unknown>
}>()

const LEGACY_PI_MAP: Record<string, AdminIconName> = {
  'pi-users': 'users',
  'pi-user-check': 'user-check',
  'pi-file': 'posts',
  'pi-comments': 'comments',
  'pi-flag': 'reports',
  'pi-shield': 'moderation',
  'pi-inbox': 'appeals',
  'pi-history': 'audit',
  'pi-lock': 'lock',
  'pi-unlock': 'unlock',
  'pi-check-circle': 'check',
  'pi-exclamation-triangle': 'warning',
  'pi-times-circle': 'x-circle',
  'pi-clock': 'clock',
  'pi-bolt': 'sparkles'
}

const resolvedIcon = computed<AdminIconName | null>(() => {
  if (!props.icon.startsWith('pi-')) {
    return props.icon as AdminIconName
  }
  return LEGACY_PI_MAP[props.icon] ?? null
})
</script>
