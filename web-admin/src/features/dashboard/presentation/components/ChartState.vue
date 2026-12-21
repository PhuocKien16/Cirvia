<template>
  <div class="empty-state chart-state"><span class="chart-state-icon"><i :class="['pi', icon || 'pi-chart-bar']" aria-hidden="true" /></span><h3>{{ title }}</h3><p>{{ description }}</p></div>
</template>
<script setup lang="ts">
defineProps<{ title: string; description: string; icon?: string }>()
</script>
<style scoped>
.chart-state { display: flex; flex-direction: column; justify-content: center; align-items: center; min-height: 210px; padding: 28px 24px; }
.chart-state-icon { display: grid; place-items: center; width: 48px; height: 48px; border: 1px solid var(--border-color); background: var(--bg-color); border-radius: var(--radius-md); color: var(--text-muted); font-size: 20px; }
</style>
