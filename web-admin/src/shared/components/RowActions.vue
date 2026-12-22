<template>
  <Button
    class="row-menu-trigger"
    text
    rounded
    severity="secondary"
    :aria-label="label"
    v-tooltip.top="label"
    aria-haspopup="menu"
    :aria-controls="menuId"
    :aria-expanded="open"
    @click="menu?.toggle($event)"
  >
    <AdminIcon name="more" :size="16" />
  </Button>
  <Menu
    :id="menuId"
    ref="menu"
    :model="items"
    class="row-menu"
    popup
    @show="open = true"
    @hide="open = false"
  />
</template>

<script setup lang="ts">
import { ref, useId } from 'vue'
import Button from 'primevue/button'
import Menu from 'primevue/menu'
import type { MenuItem } from 'primevue/menuitem'
import AdminIcon from './AdminIcon.vue'

defineProps<{ items: MenuItem[]; label: string }>()
const menu = ref<InstanceType<typeof Menu> | null>(null)
const open = ref(false)
const menuId = `row-actions-${useId()}`
</script>
