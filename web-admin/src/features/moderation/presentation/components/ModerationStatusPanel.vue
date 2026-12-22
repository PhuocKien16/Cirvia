<template>
  <section class="surface status-panel" aria-labelledby="ai-status-panel-title">
    <header class="card-heading">
      <div>
        <h2 id="ai-status-panel-title">Trạng thái vận hành AI Moderation</h2>
        <p>Thông tin cấu hình runtime thực tế từ máy chủ (không tiết lộ khóa bí mật)</p>
      </div>
      <Tag
        :value="status?.enabled && status?.keyConfigured ? 'Đang kích hoạt' : 'Chưa kích hoạt đầy đủ'"
        :severity="status?.enabled && status?.keyConfigured ? 'success' : 'warn'"
      />
    </header>

    <div v-if="!status" class="status-body">
      <AdminEmptyState
        icon="server"
        title="Chưa có thông tin trạng thái AI"
        description="Nhấn Làm mới để truy vấn trạng thái kết nối và cấu hình AI Moderation từ Backend."
      />
    </div>

    <div v-else class="status-body">
      <div class="status-cards">
        <div class="status-item">
          <span class="status-item-label">Chế độ vận hành</span>
          <strong>Chỉ quan sát (Observe-only)</strong>
          <small>AI chỉ phân loại &amp; gợi ý; quản trị viên quyết định xử lý.</small>
        </div>

        <div class="status-item">
          <span class="status-item-label">Trạng thái bật AI</span>
          <strong>{{ status.enabled ? 'Đã bật (CIRVIA_MODERATION_ENABLED)' : 'Đang tắt' }}</strong>
          <small>
            {{
              status.keyConfigured
                ? 'Khóa kết nối OpenAI đã được nạp trên máy chủ.'
                : 'Chưa cấu hình OPENAI_API_KEY trên Backend.'
            }}
          </small>
        </div>

        <div class="status-item">
          <span class="status-item-label">Model &amp; Quy tắc</span>
          <strong>{{ status.model }}</strong>
          <small>Bộ quy tắc: {{ status.ruleVersion }}</small>
        </div>

        <div class="status-item">
          <span class="status-item-label">Kho lưu trữ lịch sử</span>
          <strong>{{ status.storageState === 'READY' ? 'Sẵn sàng (READY)' : status.storageState }}</strong>
          <small>
            Hỗ trợ phân tích lại có kiểm toán:
            {{ status.retrySupported ? 'Có (V18)' : 'Chưa bật' }}
          </small>
        </div>

        <div class="status-item">
          <span class="status-item-label">Thang điểm Risk Score</span>
          <strong>{{ status.rankingEnabled ? 'Đã hiệu chỉnh & bật' : 'Chưa bật (giữ trống)' }}</strong>
          <small>
            {{
              status.rankingEnabled
                ? 'Tính điểm ưu tiên theo trọng số được duyệt.'
                : 'Chỉ hiển thị mức ưu tiên theo cờ quy tắc và điểm nhóm gốc 0–1.'
            }}
          </small>
        </div>

        <div class="status-item">
          <span class="status-item-label">Tiến trình trong bộ nhớ</span>
          <strong>{{ status.pendingInProcess }} đang chạy · {{ status.persistencePending ?? 0 }} chờ ghi DB</strong>
          <small>Theo dõi công việc bất đồng bộ trên tiến trình Backend.</small>
        </div>
      </div>

      <div v-if="statistics && statistics.totalRecords > 0" class="status-distribution">
        <h3>Phân bố kết quả theo bộ lọc hiện tại ({{ statistics.totalRecords.toLocaleString('vi-VN') }} bản ghi)</h3>
        <div v-for="bucket in buckets" :key="bucket.label" class="dist-row">
          <span>{{ bucket.label }}</span>
          <div class="dist-track">
            <span :style="{ width: `${(bucket.count / statistics.totalRecords) * 100}%`, background: bucket.color }" />
          </div>
          <strong>{{ bucket.count.toLocaleString('vi-VN') }}</strong>
        </div>
        <small class="dist-asof">Thời điểm đối chiếu: {{ contentDate(statistics.asOf) }}</small>
      </div>
    </div>
  </section>
</template>

<script setup lang="ts">
import { computed } from 'vue'
import Tag from 'primevue/tag'
import AdminEmptyState from '@/shared/components/AdminEmptyState.vue'
import { contentDate } from '@/shared/utils/content-format'
import type { ModerationStatistics, ModerationStatus } from '../../domain/moderation'

const props = defineProps<{
  status: ModerationStatus | null
  statistics: ModerationStatistics | null
}>()

const buckets = computed(() => [
  {
    label: 'Phân tích hoàn tất',
    count: props.statistics?.completed ?? 0,
    color: 'var(--success-color)'
  },
  {
    label: 'Lỗi hoặc hết thời gian chờ',
    count: props.statistics?.failed ?? 0,
    color: 'var(--danger-color)'
  },
  {
    label: 'Chưa thể phân tích (provider tạm ngưng)',
    count: props.statistics?.unavailable ?? 0,
    color: 'var(--warning-color)'
  }
])
</script>

<style scoped>
.status-panel { overflow: hidden; }
.status-body { padding: 22px; display: grid; gap: 22px; }
.status-cards {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 14px;
}
.status-item {
  padding: 16px;
  border-radius: var(--radius-md);
  border: 1px solid var(--border-color);
  background: var(--surface-subtle);
  display: grid;
  gap: 5px;
}
.status-item-label {
  font-size: 11.5px;
  font-weight: 700;
  text-transform: uppercase;
  letter-spacing: 0.6px;
  color: var(--text-muted);
}
.status-item strong { font-size: 14px; font-weight: 700; color: var(--text-color); }
.status-item small { font-size: 12px; color: var(--text-muted); line-height: 1.5; }
.status-distribution {
  padding: 18px 20px;
  border-radius: var(--radius-md);
  border: 1px solid var(--border-color);
  background: var(--surface-subtle);
  display: grid;
  gap: 14px;
}
.status-distribution h3 { font-size: 14px; font-weight: 700; }
.dist-row {
  display: grid;
  grid-template-columns: 220px 1fr 64px;
  align-items: center;
  gap: 12px;
  font-size: 13px;
}
.dist-track {
  height: 9px;
  border-radius: 999px;
  background: var(--surface-elevated);
  overflow: hidden;
}
.dist-track span { display: block; height: 100%; border-radius: 999px; }
.dist-row strong { text-align: right; font-variant-numeric: tabular-nums; }
.dist-asof { font-size: 12px; color: var(--text-muted); }

@media (max-width: 1023px) {
  .status-cards { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 767px) {
  .status-cards { grid-template-columns: minmax(0, 1fr); }
  .dist-row { grid-template-columns: 140px 1fr 48px; }
}
</style>
