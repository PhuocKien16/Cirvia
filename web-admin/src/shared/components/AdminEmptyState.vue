<template>
  <div class="empty-state" role="status">
    <div class="empty-state-icon">
      <AdminIcon :name="icon" :size="22" />
    </div>
    <h3>{{ title }}</h3>
    <p v-if="description">{{ description }}</p>
    <div v-if="$slots.actions" style="margin-top: 14px">
      <slot name="actions" />
    </div>
  </div>
</template>

<script setup lang="ts">
import AdminIcon, { type AdminIconName } from './AdminIcon.vue'

withDefaults(
  defineProps<{
    title: string
    description?: string
    icon?: AdminIconName
  }>(),
  {
    icon: 'inbox'
  }
)
</script>
