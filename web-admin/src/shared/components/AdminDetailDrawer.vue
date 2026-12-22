<template>
  <Drawer
    :visible="visible"
    position="right"
    class="admin-detail-drawer"
    :dismissable="dismissable"
    :closable="dismissable"
    :close-on-escape="dismissable"
    @update:visible="$emit('update:visible', $event)"
  >
    <template #header>
      <div class="drawer-header-block">
        <h2>{{ title }}</h2>
        <p v-if="subtitle">{{ subtitle }}</p>
      </div>
    </template>
    <div class="drawer-sections">
      <slot />
    </div>
  </Drawer>
</template>

<script setup lang="ts">
import Drawer from 'primevue/drawer'

withDefaults(
  defineProps<{
    visible: boolean
    title: string
    subtitle?: string
    dismissable?: boolean
  }>(),
  {
    dismissable: true
  }
)

defineEmits<{
  'update:visible': [value: boolean]
}>()
</script>
