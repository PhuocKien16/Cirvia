<template>
  <article class="surface chart-card" aria-labelledby="report-status-chart-title" :aria-busy="loading">
    <header class="card-heading"><div><h2 id="report-status-chart-title">Trạng thái báo cáo</h2><p>Phân bố trên toàn hệ thống</p></div><i class="pi pi-chart-pie card-heading-icon" aria-hidden="true" /></header>
    <div v-if="loading" class="chart-skeleton" role="status" aria-label="Đang tải trạng thái báo cáo"><Skeleton shape="circle" size="9rem" /><Skeleton width="6rem" height="6rem" /></div>
    <ChartState v-else-if="!statistics" icon="pi-exclamation-circle" title="Chưa tải được thống kê" :description="error || 'Hãy làm mới để thử lại.'" />
    <ChartState v-else-if="statistics.total === 0" icon="pi-check-circle" title="Chưa có báo cáo" description="Các trạng thái sẽ xuất hiện khi có báo cáo từ cộng đồng." />
    <div v-else class="donut-content">
      <div class="report-donut" :style="{ background: gradient }" role="img" :aria-label="summary"><div class="donut-center" aria-hidden="true"><strong>{{ statistics.total.toLocaleString('vi-VN') }}</strong><span>Báo cáo</span></div></div>
      <ul class="chart-legend" aria-label="Số báo cáo theo trạng thái"><li v-for="segment in segments" :key="segment.label"><span class="legend-dot" :style="{ background: segment.color }" /><span>{{ segment.label }}</span><strong>{{ segment.value.toLocaleString('vi-VN') }}</strong></li></ul>
    </div>
  </article>
</template>
<script setup lang="ts">
import { computed } from 'vue'
import Skeleton from 'primevue/skeleton'
import type { ReportsStatistics } from '@/features/reports/domain/report'
import ChartState from './ChartState.vue'
const props = defineProps<{ statistics: ReportsStatistics | null; loading: boolean; error?: string | null }>()
const segments = computed(() => [
  { label: 'Chờ xử lý', value: props.statistics?.PENDING ?? 0, color: 'var(--chart-pending)' },
  { label: 'Đã xem xét', value: props.statistics?.REVIEWED ?? 0, color: 'var(--chart-reviewed)' },
  { label: 'Đã giải quyết', value: props.statistics?.RESOLVED ?? 0, color: 'var(--chart-resolved)' },
  { label: 'Đã bác bỏ', value: props.statistics?.DISMISSED ?? 0, color: 'var(--chart-dismissed)' }
])
const gradient = computed(() => {
  let offset = 0
  return `conic-gradient(${segments.value.map(segment => {
    const start = offset; offset += segment.value / (props.statistics?.total || 1) * 360
    return `${segment.color} ${start}deg ${offset}deg`
  }).join(', ')})`
})
const summary = computed(() => segments.value.map(segment => `${segment.label}: ${segment.value}`).join('; '))
</script>
<style scoped>
.donut-content { display: flex; align-items: center; justify-content: center; gap: 20px; padding: 32px 20px; min-height: 232px; }
.report-donut { width: 132px; height: 132px; flex-shrink: 0; border-radius: 50%; display: grid; place-items: center; }
.donut-center { width: 98px; height: 98px; border-radius: 50%; background: var(--surface-color); display: flex; align-items: center; justify-content: center; flex-direction: column; }
.donut-center strong { font-size: 28px; font-weight: 650; line-height: 1.3; }
.donut-center span { font-size: 12px; color: var(--text-muted); margin-top: 3px; }
.chart-legend { list-style: none; display: grid; gap: 16px; flex: 1; min-width: 0; max-width: 200px; }
.chart-legend li { display: flex; align-items: center; gap: 7px; font-size: 12px; color: var(--text-muted); white-space: nowrap; }
.legend-dot { display: block; width: 7px; height: 7px; border-radius: 50%; flex-shrink: 0; }
.chart-legend strong { color: var(--text-color); margin-left: auto; font-size: 12px; font-variant-numeric: tabular-nums; }
.chart-skeleton { display: flex; align-items: center; justify-content: center; gap: 24px; padding: 40px 20px; min-height: 232px; }
</style>
