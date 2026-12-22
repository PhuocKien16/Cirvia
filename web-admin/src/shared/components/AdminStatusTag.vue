<template>
  <Tag :value="label" :severity="severity" />
</template>

<script setup lang="ts">
import Tag from 'primevue/tag'

withDefaults(
  defineProps<{
    label: string
    severity?: 'success' | 'info' | 'warn' | 'danger' | 'secondary' | 'contrast'
  }>(),
  {
    severity: 'secondary'
  }
)
</script>
