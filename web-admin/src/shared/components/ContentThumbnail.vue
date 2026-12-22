<template>
  <span class="content-thumbnail">
    <img v-if="source && !failed" :src="source" :alt="alt" loading="lazy" referrerpolicy="no-referrer" @error="failed = true" />
    <span v-else role="img" :aria-label="source ? 'Ảnh không khả dụng' : 'Bài viết không có ảnh'"><i class="pi pi-image" aria-hidden="true" /></span>
  </span>
</template>
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useContentImages } from '@/shared/application/use-content-images'
const props = defineProps<{ url?: string; alt: string }>()
const sources=useContentImages(computed(()=>props.url?[props.url]:[]))
const source = computed(() => sources.value[0]), failed = ref(false)
watch(source, () => { failed.value = false })
</script>
<style scoped>
.content-thumbnail { display: block; width: 48px; height: 48px; flex-shrink: 0; overflow: hidden; border-radius: var(--radius-sm); border: 1px solid var(--border-color); background: var(--surface-subtle); }
.content-thumbnail img { width: 100%; height: 100%; object-fit: cover; }
.content-thumbnail > span { height: 100%; display: grid; place-items: center; color: var(--text-muted); font-size: 17px; }
</style>
