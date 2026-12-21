<template>
  <article class="surface chart-card activity-chart" aria-labelledby="activity-chart-title" :aria-busy="loading">
    <header class="card-heading">
      <div><h2 id="activity-chart-title">Xu hướng hoạt động &amp; kiểm duyệt</h2><p>{{ subtitle }}</p></div>
      <div class="activity-controls">
        <div class="period-filter" role="group" aria-label="Chế độ thống kê">
          <Button v-for="option in activityModes" :key="option.value" :label="option.label" severity="secondary" :text="selection.mode !== option.value"
            :class="{ 'period-selected': selection.mode === option.value }" :aria-pressed="selection.mode === option.value" @click="emit('mode', option.value)" />
        </div>
        <label class="period-input-label" for="activity-period">{{ periodLabel }}</label>
        <input id="activity-period" class="period-input" :type="inputType" :aria-label="periodLabel" :value="selection.period"
          :min="selection.mode === 'YEAR' ? '1971' : selection.mode === 'MONTH' ? '1971-01' : '1971-01-01'"
          :max="selection.mode === 'YEAR' ? '9998' : selection.mode === 'MONTH' ? '9998-12' : '9998-12-31'"
          @change="emit('period', ($event.target as HTMLInputElement).value)" />
      </div>
    </header>
    <div v-if="loading" class="activity-loading" role="status" aria-label="Đang tải biểu đồ"><Skeleton height="13rem" /></div>
    <div v-else-if="error" class="activity-error" role="alert"><ChartState icon="pi-exclamation-circle" title="Chưa tải được biểu đồ" :description="error" /><Button label="Thử lại" icon="pi pi-refresh" outlined size="small" @click="emit('retry')" /></div>
    <template v-else-if="data">
      <p v-if="!data.resolvedReportsComplete" class="activity-note" role="status">Chưa thể thống kê báo cáo đã xử lý: {{ data.unbucketedResolvedReports }} báo cáo kết thúc thiếu thời điểm xử lý. Hai chỉ số còn lại vẫn có dữ liệu.</p>
      <div class="plot-scroll">
        <div class="plot-wrap">
          <svg viewBox="0 0 720 258" role="img" aria-labelledby="activity-svg-title activity-svg-desc" class="activity-svg">
            <title id="activity-svg-title">Biểu đồ cột nhóm: Bài viết mới, Báo cáo mới, Báo cáo đã xử lý</title>
            <desc id="activity-svg-desc">{{ subtitle }}. Trục số lượng bắt đầu từ 0. Di chuột hoặc dùng phím Tab vào cột để xem đủ ba số liệu.</desc>
            <g v-for="tick in scale.ticks" :key="tick" aria-hidden="true">
              <line x1="48" x2="704" :y1="y(tick)" :y2="y(tick)" class="grid-line" />
              <text x="40" :y="y(tick) + 4" text-anchor="end" class="axis-label">{{ tick.toLocaleString('vi-VN') }}</text>
            </g>
            <g v-for="(bucket, index) in data.buckets" :key="bucket.start" tabindex="0" role="img" :aria-label="activityTooltip(data, bucket)"
              class="bucket-group" @mouseenter="active = index" @mouseleave="active = null" @focus="active = index" @blur="active = null">
              <title>{{ activityTooltip(data, bucket) }}</title>
              <rect :x="48 + index * groupWidth" y="12" :width="groupWidth" height="200" fill="transparent" />
              <rect v-for="(series, seriesIndex) in activitySeries" :key="series.key" :x="barX(index, seriesIndex)" :y="y(bucket[series.key] ?? 0)"
                :width="barWidth" :height="(bucket[series.key] ?? 0) / scale.max * 190" rx="3" :fill="series.color" />
              <text v-if="index % labelStride === 0 || index === data.buckets.length - 1" :x="48 + (index + .5) * groupWidth" y="232" text-anchor="middle" class="axis-label">{{ bucket.label }}</text>
            </g>
          </svg>
          <div v-if="active !== null && data.buckets[active]" class="activity-tooltip" role="tooltip" :style="{ left: `${Math.min(65, Math.max(2, active / data.buckets.length * 100))}%` }">{{ activityTooltip(data, data.buckets[active]) }}</div>
        </div>
      </div>
      <p v-if="empty" class="activity-empty" role="status">Chưa có hoạt động trong khoảng thời gian này. Các số liệu hiện tại bằng 0.</p>
    </template>
    <div class="activity-legend" aria-label="Chú giải biểu đồ"><span v-for="series in activitySeries" :key="series.key"><i class="legend-dot" :style="{ background: series.color }" />{{ series.label }}</span></div>
  </article>
</template>
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import Button from 'primevue/button'
import Skeleton from 'primevue/skeleton'
import { activityModes, activityScale, activitySeries, activityTooltip, type ActivityMode, type ActivityQuery, type DashboardActivity } from '../../domain/dashboard-activity'
import ChartState from './ChartState.vue'
const props = defineProps<{ selection: ActivityQuery; data: DashboardActivity | null; loading: boolean; error: string | null }>()
const emit = defineEmits<{ mode: [value: ActivityMode]; period: [value: string]; retry: [] }>()
const active = ref<number | null>(null)
watch(() => props.data, () => { active.value = null })
const inputType = computed(() => ({ DAY: 'date', MONTH: 'month', YEAR: 'number' }[props.selection.mode]))
const periodLabel = computed(() => ({ DAY: 'Ngày thống kê', MONTH: 'Tháng thống kê', YEAR: 'Năm thống kê' }[props.selection.mode]))
const subtitle = computed(() => `${props.selection.period} · ${ { DAY: 'Theo giờ', MONTH: 'Theo ngày', YEAR: 'Theo tháng' }[props.selection.mode]} · Giờ Việt Nam`)
const scale = computed(() => props.data ? activityScale(props.data) : { max: 4, ticks: [0, 1, 2, 3, 4] })
const groupWidth = computed(() => 656 / (props.data?.buckets.length || 24))
const barWidth = computed(() => Math.min(10, (groupWidth.value - 6) / 3))
const labelStride = computed(() => props.data && props.data.buckets.length > 12 ? Math.ceil(props.data.buckets.length / 8) : 1)
const empty = computed(() => props.data?.resolvedReportsComplete && props.data.buckets.every(b => !b.newPosts && !b.newReports && !b.resolvedReports))
const y = (value: number) => 206 - value / scale.value.max * 190
const barX = (index: number, series: number) => 48 + (index + .5) * groupWidth.value + (series - 1.5) * barWidth.value
</script>
<style scoped>
.activity-chart { display: flex; flex-direction: column; min-width: 0; }
.activity-controls { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 8px; max-width: 240px; }
.period-filter { display: flex; gap: 4px; padding: 4px; background: var(--bg-color); border: 1px solid var(--border-color); border-radius: var(--radius-sm); }
.period-filter :deep(.p-button) { padding: 5px 10px; font-size: 12px; border: 0; }
.period-filter :deep(.period-selected) { background: var(--surface-color); color: var(--primary-color); box-shadow: var(--card-shadow); }
.period-input-label { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
.period-input { border: 1px solid var(--border-color); border-radius: var(--radius-sm); background: var(--surface-color); color: var(--text-color); padding: 6px 8px; font: inherit; font-size: 12px; max-width: 160px; color-scheme: inherit; }
.plot-scroll { overflow-x: auto; padding: 0 12px; }
.plot-wrap { position: relative; min-width: 540px; }
.activity-svg { display: block; width: 100%; height: auto; min-height: 220px; }
.axis-label { fill: var(--text-muted); font-size: 11px; font-family: inherit; }
.grid-line { stroke: var(--border-color); stroke-width: 1; }
.bucket-group:focus { outline: none; }
.bucket-group:focus > rect:first-of-type { stroke: var(--primary-color); stroke-width: 1; }
.activity-tooltip { position: absolute; top: 6px; z-index: 2; max-width: 230px; padding: 10px; border: 1px solid var(--border-color); border-radius: var(--radius-sm); background: var(--surface-color); color: var(--text-color); box-shadow: var(--card-shadow); font-size: 12px; line-height: 1.7; pointer-events: none; }
.activity-legend { display: flex; flex-wrap: wrap; gap: 16px; justify-content: center; padding: 4px 16px 20px; color: var(--text-muted); font-size: 12px; margin-top: auto; }
.activity-legend > span { display: flex; align-items: center; gap: 6px; }
.legend-dot { width: 7px; height: 7px; display: inline-block; border-radius: 50%; }
.activity-loading { padding: 16px 24px; min-height: 240px; }
.activity-error { display: grid; justify-items: center; padding-bottom: 20px; }
.activity-note, .activity-empty { color: var(--text-muted); font-size: 12px; padding: 0 24px 12px; margin: 0; }
@media (max-width: 767px) { .card-heading { align-items: start; flex-direction: column; gap: 12px; } .activity-controls { max-width: none; justify-content: flex-start; } }
</style>
