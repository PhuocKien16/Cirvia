<template>
  <div class="admin-timeline" role="list">
    <div v-for="item in items" :key="item.id" class="timeline-item" role="listitem">
      <div class="timeline-dot" :class="`tone-${item.tone || 'info'}`">
        <AdminIcon :name="item.icon || 'clock'" :size="14" />
      </div>
      <div class="timeline-body">
        <div class="timeline-head">
          <strong>{{ item.title }}</strong>
          <time v-if="item.timestamp">{{ item.timestamp }}</time>
        </div>
        <p v-if="item.subtitle" class="timeline-sub">{{ item.subtitle }}</p>
        <p v-if="item.note" class="timeline-note">{{ item.note }}</p>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import AdminIcon, { type AdminIconName } from './AdminIcon.vue'

export interface AdminTimelineEntry {
  id: string | number
  title: string
  subtitle?: string | null
  note?: string | null
  timestamp?: string | null
  icon?: AdminIconName
  tone?: 'info' | 'success' | 'warn' | 'danger'
}

defineProps<{
  items: AdminTimelineEntry[]
}>()
</script>
