<template>
  <article
    class="surface chart-card"
    aria-labelledby="report-target-chart-title"
    :aria-busy="loading"
  >
    <header class="card-heading">
      <div>
        <h2 id="report-target-chart-title">Phân bố đối tượng bị báo cáo</h2>
        <p>Tổng hợp trực tiếp từ toàn bộ dữ liệu báo cáo trên máy chủ</p>
      </div>
      <AdminIcon name="reports" :size="18" class="card-heading-icon" />
    </header>

    <div
      v-if="loading"
      class="bar-skeleton"
      role="status"
      aria-label="Đang tải phân bố đối tượng bị báo cáo"
    >
      <Skeleton height="2.2rem" />
      <Skeleton height="2.2rem" />
    </div>
    <ChartState
      v-else-if="!counts"
      title="Chưa có số liệu tổng hợp"
      :description="
        error || 'Không tải được phân bố đối tượng báo cáo. Hãy làm mới để thử lại.'
      "
    />
    <ChartState
      v-else-if="total === 0"
      icon="pi-check-circle"
      title="Chưa có báo cáo"
      description="Phân bố bài viết và bình luận bị báo cáo sẽ hiển thị khi có dữ liệu."
    />
    <div
      v-else
      class="target-chart"
      role="img"
      :aria-label="`Bài viết: ${counts.POST} báo cáo; Bình luận: ${counts.COMMENT} báo cáo`"
    >
      <div v-for="item in bars" :key="item.key" class="target-bar">
        <div class="target-bar-label">
          <span class="target-bar-title">
            <AdminIcon :name="item.icon" :size="16" />
            <span>{{ item.label }}</span>
          </span>
          <strong>
            {{ item.value.toLocaleString('vi-VN') }}
            <small>({{ item.percent }}%)</small>
          </strong>
        </div>
        <div class="target-bar-track">
          <span :style="{ width: `${item.percent}%`, background: item.color }" />
        </div>
      </div>
      <p class="target-chart-note">
        <AdminIcon name="info" :size="14" />
        <span>Tổng hợp chính xác trên toàn bộ {{ total.toLocaleString('vi-VN') }} báo cáo</span>
      </p>
    </div>
  </article>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import Skeleton from 'primevue/skeleton'
import AdminIcon, { type AdminIconName } from '@/shared/components/AdminIcon.vue'
import ChartState from './ChartState.vue'

const props = defineProps<{
  counts: { POST: number; COMMENT: number } | null
  loading: boolean
  error?: string | null
}>()

const total = computed(() => (props.counts ? props.counts.POST + props.counts.COMMENT : 0))

const bars = computed<
  Array<{
    key: string
    label: string
    value: number
    percent: number
    icon: AdminIconName
    color: string
  }>
>(() => {
  const postVal = props.counts?.POST ?? 0
  const commentVal = props.counts?.COMMENT ?? 0
  const sum = Math.max(postVal + commentVal, 1)
  return [
    {
      key: 'POST',
      label: 'Bài viết',
      value: postVal,
      percent: Math.round((postVal / sum) * 100),
      icon: 'posts',
      color: 'var(--primary-color)'
    },
    {
      key: 'COMMENT',
      label: 'Bình luận',
      value: commentVal,
      percent: Math.round((commentVal / sum) * 100),
      icon: 'comments',
      color: 'var(--success-color)'
    }
  ]
})
</script>

<style scoped>
.target-chart { padding: 26px 22px 20px; display: grid; gap: 22px; }
.target-bar-label {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
  margin-bottom: 9px;
  font-size: 13px;
}
.target-bar-title { display: inline-flex; align-items: center; gap: 8px; font-weight: 600; }
.target-bar-label strong { font-size: 13.5px; font-weight: 700; font-variant-numeric: tabular-nums; }
.target-bar-label small {
  margin-left: 5px;
  color: var(--text-muted);
  font-weight: 500;
  font-size: 12px;
}
.target-bar-track {
  height: 11px;
  background: var(--surface-elevated);
  border-radius: 999px;
  overflow: hidden;
}
.target-bar-track > span {
  display: block;
  height: 100%;
  border-radius: 999px;
  transition: width 0.24s ease;
}
.target-chart-note {
  display: flex;
  align-items: center;
  gap: 7px;
  padding-top: 4px;
  color: var(--text-muted);
  font-size: 12px;
}
.bar-skeleton { padding: 36px 22px; display: grid; gap: 24px; }
</style>
