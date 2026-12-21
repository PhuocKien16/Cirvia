<template>
  <article class="surface metric-card" :class="`metric-${tone || 'blue'}`">
    <div class="metric-top"><span>{{ label }}</span><span class="metric-icon"><i :class="['pi', icon]" aria-hidden="true" /></span></div>
    <Skeleton v-if="loading" height="2.4rem" width="5rem" />
    <strong v-else class="metric-value">{{ value?.toLocaleString('vi-VN') ?? '—' }}</strong>
    <p class="metric-note"><slot>{{ note }}</slot></p>
  </article>
</template>
<script setup lang="ts">
import Skeleton from 'primevue/skeleton'
defineProps<{ label: string; value?: number | null; icon: string; note?: string; loading?: boolean; tone?: 'blue' | 'green' | 'slate' | 'amber' }>()
</script>
