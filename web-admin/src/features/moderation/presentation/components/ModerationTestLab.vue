<template>
  <section class="surface lab-panel" aria-labelledby="ai-lab-title" :aria-busy="lab.loading">
    <header class="lab-header">
      <div>
        <div class="lab-title-row">
          <span class="lab-icon">
            <AdminIcon name="flask" :size="19" />
          </span>
          <h2 id="ai-lab-title">AI Test Lab · Kiểm thử văn bản tiếng Việt</h2>
        </div>
        <p class="supporting">
          Môi trường hộp cát (Sandbox) phân tích trực tiếp bằng provider hiện tại. Kết quả không lưu lịch sử, không tăng KPI và tuyệt đối không tác động tài khoản hay bài viết thật.
        </p>
      </div>
      <span class="soft-badge">Sandbox cô lập</span>
    </header>

    <form class="lab-form" @submit.prevent="lab.analyze()">
      <div class="field">
        <label for="lab-text">Văn bản thử nghiệm tổng hợp (không nhập dữ liệu nhạy cảm hoặc thông tin cá nhân)</label>
        <Textarea
          id="lab-text"
          v-model="lab.text"
          rows="5"
          maxlength="3000"
          :disabled="lab.loading"
          placeholder="Nhập mẫu câu tiếng Việt cần đánh giá thử, ví dụ: Hôm nay nhóm mình cùng tổ chức buổi chia sẻ kỹ năng lập trình..."
        />
        <div class="lab-meta-bar">
          <small>{{ lab.text.length }}/3000 đơn vị UTF-16</small>
          <small>Giới hạn bảo vệ ngân sách: tối đa 6 lượt/phút &amp; 20 lượt/giờ mỗi quản trị viên</small>
        </div>
      </div>

      <div class="lab-consent">
        <Checkbox input-id="lab-synthetic" v-model="lab.synthetic" binary :disabled="lab.loading" />
        <label for="lab-synthetic">
          Tôi xác nhận văn bản trên là mẫu thử nghiệm tổng hợp, không chứa thông tin riêng tư của người dùng thực.
        </label>
      </div>

      <div class="lab-actions">
        <Button
          type="submit"
          label="Chạy phân tích thử"
          :loading="lab.loading"
          :disabled="!lab.synthetic || !lab.text.trim() || lab.loading"
        >
          <template #icon>
            <AdminIcon name="sparkles" :size="15" />
          </template>
        </Button>
        <Button
          type="button"
          label="Xóa văn bản & kết quả"
          outlined
          severity="secondary"
          :disabled="lab.loading || (!lab.text && !lab.response && !lab.error)"
          @click="lab.clear()"
        />
      </div>
    </form>

    <Message v-if="lab.error" severity="error" :closable="false">{{ lab.error }}</Message>

    <div v-if="lab.loading" class="lab-loading" role="status">
      <Skeleton height="3rem" />
      <Skeleton height="9rem" />
    </div>

    <div v-if="lab.response && !lab.loading" class="lab-result" aria-live="polite">
      <div class="lab-result-head">
        <h3>Kết quả đánh giá từ AI Provider</h3>
        <div class="lab-tags">
          <Tag
            :value="analysisLabel(lab.response.provider.analysisStatus)"
            :severity="analysisSeverity(lab.response.provider.analysisStatus)"
          />
          <Tag value="Không lưu DB" severity="secondary" />
          <Tag
            v-if="lab.response.decision.priorityLevel"
            :value="`Ưu tiên: ${priorityLabel(lab.response.decision.priorityLevel)}`"
            :severity="prioritySeverity(lab.response.decision.priorityLevel)"
          />
        </div>
      </div>

      <Message v-if="lab.response.provider.errorCode" severity="warn" :closable="false">
        {{ providerError(lab.response.provider.errorCode) }} ({{ lab.response.provider.errorCode }}) — chưa có kết luận phân loại.
      </Message>

      <dl class="kv-grid">
        <div class="kv-item">
          <dt>Gợi ý quy trình</dt>
          <dd>{{ actionLabel(lab.response.decision.recommendedAction) }}</dd>
        </div>
        <div class="kv-item">
          <dt>Model phản hồi</dt>
          <dd>{{ lab.response.provider.model ?? 'Chưa có phản hồi hợp lệ' }}</dd>
        </div>
        <div class="kv-item">
          <dt>Điểm tổng hợp Cirvia</dt>
          <dd>{{ score(lab.response.decision.riskPriorityScore) }}</dd>
        </div>
        <div class="kv-item">
          <dt>Bộ quy tắc &amp; thời gian</dt>
          <dd>{{ lab.response.decision.ruleVersion }} · {{ contentDate(lab.response.evaluatedAt) }}</dd>
        </div>
      </dl>

      <p class="lab-disclaimer">
        Lưu ý: Tín hiệu gốc (0–1) phản ánh mức độ khớp của model theo từng nhóm nội dung, không phải tỷ lệ chính xác (%) đã kiểm chứng.
      </p>

      <DataTable
        v-if="rows.length"
        :value="rows"
        data-key="name"
        size="small"
        aria-label="Kết quả Test Lab theo từng nhóm"
      >
        <Column header="Nhóm nội dung">
          <template #body="{ data }">
            <strong>{{ categoryLabel(data.name) }}</strong>
            <small class="code-sub">{{ data.name }}</small>
          </template>
        </Column>
        <Column header="Cờ phát hiện">
          <template #body="{ data }">
            <Tag
              :value="data.flag === null ? 'Chưa xác định' : data.flag ? 'Có gắn cờ' : 'Không'"
              :severity="data.flag ? 'danger' : 'secondary'"
            />
          </template>
        </Column>
        <Column header="Tín hiệu model (0–1)">
          <template #body="{ data }">
            <code>{{ probability(data.score) }}</code>
          </template>
        </Column>
      </DataTable>

      <div v-if="lab.response.decision.reasonCodes.length" class="reason-pills">
        <Tag
          v-for="reason in lab.response.decision.reasonCodes"
          :key="reason"
          :value="reasonLabel(reason)"
          severity="info"
        />
      </div>
    </div>
  </section>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount } from 'vue'
import Button from 'primevue/button'
import Checkbox from 'primevue/checkbox'
import Column from 'primevue/column'
import DataTable from 'primevue/datatable'
import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import Tag from 'primevue/tag'
import Textarea from 'primevue/textarea'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { contentDate } from '@/shared/utils/content-format'
import { useModerationLab } from '../../application/use-moderation-lab'
import {
  actionLabel,
  analysisLabel,
  analysisSeverity,
  categoryLabel,
  priorityLabel,
  prioritySeverity,
  probability,
  providerError,
  reasonLabel,
  score
} from '../moderation-format'

const lab = useModerationLab()

const rows = computed(() =>
  lab.response
    ? Object.entries(lab.response.provider.categoryFlags).map(([name, flag]) => ({
        name,
        flag,
        score: lab.response!.provider.categoryScores[name]
      }))
    : []
)

onBeforeUnmount(() => lab.clear())
</script>

<style scoped>
.lab-panel { padding: 24px; display: grid; gap: 20px; min-width: 0; }
.lab-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
  flex-wrap: wrap;
}
.lab-title-row { display: flex; align-items: center; gap: 10px; margin-bottom: 6px; }
.lab-title-row h2 { font-size: 17px; font-weight: 700; }
.lab-icon {
  width: 36px;
  height: 36px;
  border-radius: 10px;
  background: var(--primary-soft);
  color: var(--primary-color);
  display: grid;
  place-items: center;
}
.lab-form { display: grid; gap: 16px; }
.lab-meta-bar {
  display: flex;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  color: var(--text-muted);
  font-size: 12px;
}
.lab-consent {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  padding: 12px 14px;
  border-radius: var(--radius-sm);
  background: var(--surface-subtle);
  border: 1px solid var(--border-color);
  font-size: 13px;
}
.lab-actions, .lab-tags, .reason-pills {
  display: flex;
  gap: 10px;
  align-items: center;
  flex-wrap: wrap;
}
.lab-loading { display: grid; gap: 12px; }
.lab-result {
  display: grid;
  gap: 16px;
  padding: 18px 20px;
  border-radius: var(--radius-md);
  border: 1px solid var(--border-color);
  background: var(--surface-subtle);
}
.lab-result-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}
.lab-result-head h3 { font-size: 15px; font-weight: 700; }
.lab-disclaimer { font-size: 12px; color: var(--text-muted); }
.code-sub { display: block; color: var(--text-muted); font-size: 11.5px; }
</style>
