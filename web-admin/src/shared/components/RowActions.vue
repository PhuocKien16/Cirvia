<template>
  <Button class="row-menu-trigger" icon="pi pi-ellipsis-h" text rounded severity="secondary" :aria-label="label" :title="label" aria-haspopup="menu" :aria-controls="menuId" :aria-expanded="open" @click="menu?.toggle($event)" />
  <Menu :id="menuId" ref="menu" :model="items" class="row-menu" popup @show="open = true" @hide="open = false" />
</template>
<script setup lang="ts">
import { ref, useId } from 'vue'
import Button from 'primevue/button'
import Menu from 'primevue/menu'
import type { MenuItem } from 'primevue/menuitem'
defineProps<{ items: MenuItem[]; label: string }>()
const menu = ref<InstanceType<typeof Menu> | null>(null), open = ref(false), menuId = `row-actions-${useId()}`
</script>
