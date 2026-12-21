<template>
  <div v-if="urls.length" class="content-media" aria-label="Ảnh đính kèm">
    <figure v-for="(url, index) in urls" :key="`${index}:${url}`">
      <a v-if="sources[index] && !failed[index]" :href="sources[index]" target="_blank" rel="noopener noreferrer" :aria-label="`Mở ảnh ${index + 1} trong tab mới`"><img :src="sources[index]" :alt="`Ảnh đính kèm ${index + 1}`" loading="lazy" referrerpolicy="no-referrer" @error="failed[index] = true" /></a>
      <div v-else class="media-fallback" role="img" :aria-label="`Không tải được ảnh ${index + 1}`"><i class="pi pi-image" aria-hidden="true" /><span>Ảnh {{ index + 1 }} không khả dụng</span></div>
      <figcaption>Ảnh {{ index + 1 }} / {{ urls.length }}</figcaption>
    </figure>
  </div>
</template>
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useContentImages } from '@/shared/application/use-content-images'
const props = defineProps<{ urls: string[] }>()
const sources = useContentImages(computed(() => props.urls))
const failed = ref<Record<number, boolean>>({})
watch(sources, () => { failed.value = {} })
</script>
<style scoped>
.content-media { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 220px), 1fr)); gap: 14px; margin-top: 20px; }
figure { min-width: 0; }
figure a { display: block; }
img, .media-fallback { width: 100%; height: 220px; border-radius: 10px; background: var(--bg-color); object-fit: contain; }
.media-fallback { display: flex; align-items: center; justify-content: center; gap: 8px; color: var(--text-muted); font-size: 13px; padding: 12px; }
figcaption { text-align: center; color: var(--text-muted); font-size: 12px; margin-top: 6px; }
</style>
