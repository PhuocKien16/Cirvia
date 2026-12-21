<template>
  <article class="surface chart-card" aria-labelledby="report-target-chart-title" :aria-busy="loading">
    <header class="card-heading"><div><h2 id="report-target-chart-title">Báo cáo theo nội dung</h2><p>Phân loại nội dung được báo cáo</p></div><i class="pi pi-chart-bar card-heading-icon" aria-hidden="true" /></header>
    <div v-if="loading" class="bar-skeleton" role="status" aria-label="Đang tải loại nội dung"><Skeleton height="2rem" /><Skeleton height="2rem" /></div>
    <ChartState v-else-if="!counts" title="Chưa có số liệu tổng hợp" :description="error || 'Thống kê theo loại chưa khả dụng cho toàn bộ báo cáo. Bạn vẫn có thể tra cứu trong danh sách.'" />
    <ChartState v-else-if="total === 0" icon="pi-check-circle" title="Chưa có báo cáo" description="Báo cáo về bài viết và bình luận sẽ được tổng hợp tại đây." />
    <div v-else class="target-chart" role="img" :aria-label="`Bài viết: ${counts.POST} báo cáo; Bình luận: ${counts.COMMENT} báo cáo`">
      <div v-for="item in bars" :key="item.label" class="target-bar"><div class="target-bar-label"><span><i :class="['pi', item.icon]" aria-hidden="true" />{{ item.label }}</span><strong>{{ item.value.toLocaleString('vi-VN') }}<small>báo cáo</small></strong></div><div class="target-bar-track"><span :style="{ width: `${item.value / Math.max(counts.POST, counts.COMMENT, 1) * 100}%`, background: item.color }" /></div></div>
      <p class="target-chart-note"><i class="pi pi-info-circle" aria-hidden="true" />Từ toàn bộ {{ total.toLocaleString('vi-VN') }} báo cáo hiện có</p>
    </div>
  </article>
</template>
<script setup lang="ts">
import { computed } from 'vue'
import Skeleton from 'primevue/skeleton'
import ChartState from './ChartState.vue'
const props = defineProps<{ counts: { POST: number; COMMENT: number } | null; loading: boolean; error?: string | null }>()
const total = computed(() => props.counts ? props.counts.POST + props.counts.COMMENT : 0)
const bars = computed(() => [{ label: 'Bài viết', value: props.counts?.POST ?? 0, icon: 'pi-file', color: 'var(--primary-color)' },
  { label: 'Bình luận', value: props.counts?.COMMENT ?? 0, icon: 'pi-comments', color: 'var(--success-color)' }])
</script>
<style scoped>
.target-chart { padding: 28px 24px 20px; display: grid; gap: 24px; }
.target-bar-label { display: flex; justify-content: space-between; gap: 12px; margin-bottom: 10px; font-size: 12px; }
.target-bar-label > span { display: flex; align-items: center; gap: 8px; }
.target-bar-label .pi { color: var(--text-muted); font-size: 13px; }
.target-bar-label strong { font-size: 13px; font-weight: 600; }
.target-bar-label small { margin-left: 6px; color: var(--text-muted); font-weight: 400; font-size: 12px; }
.target-bar-track { height: 10px; background: var(--bg-color); border-radius: 4px; overflow: hidden; }
.target-bar-track > span { display: block; height: 100%; border-radius: 4px; }
.target-chart-note { display: flex; align-items: center; gap: 6px; padding-top: 2px; color: var(--text-muted); font-size: 12px; }
.bar-skeleton { padding: 40px 24px; display: grid; gap: 30px; }
</style>
