<template>
  <section class="surface lab-panel" aria-labelledby="ai-lab-title" :aria-busy="lab.loading">
    <h2 id="ai-lab-title">AI Test Lab · văn bản tiếng Việt</h2>
    <p>Phân tích thử bằng provider hiện có. Không tạo bài viết, báo cáo, hình phạt, thông báo hoặc tăng KPI kiểm duyệt.</p>
    <form class="lab-form" @submit.prevent="lab.analyze()">
      <label for="lab-text">Văn bản tổng hợp, không chứa thông tin cá nhân hoặc bí mật</label>
      <Textarea id="lab-text" v-model="lab.text" rows="4" maxlength="3000" :disabled="lab.loading" placeholder="Ví dụ: Hôm nay nhóm mình cùng chăm sóc vườn cây." />
      <small>{{ lab.text.length }}/3000 đơn vị UTF-16 · tối đa 6 yêu cầu/phút và 20 yêu cầu/giờ/Admin; dùng chung ngân sách provider của Backend.</small>
      <div class="lab-consent"><Checkbox input-id="lab-synthetic" v-model="lab.synthetic" binary :disabled="lab.loading" /><label for="lab-synthetic">Tôi xác nhận đây là dữ liệu thử nghiệm tổng hợp, không phải nội dung riêng tư của người dùng.</label></div>
      <div class="lab-actions"><Button type="submit" label="Phân tích thử" icon="pi pi-sparkles" :loading="lab.loading" :disabled="!lab.synthetic || !lab.text.trim() || lab.loading" /><Button label="Xóa văn bản và kết quả" text :disabled="lab.loading" @click="lab.clear()" /></div>
    </form>
    <Message v-if="lab.error" severity="error" :closable="false">{{ lab.error }}</Message>
    <p v-if="lab.loading" role="status">Đang chờ kết quả thật từ Backend…</p>
    <div v-if="lab.response" class="lab-result" aria-live="polite">
      <div class="lab-tags"><Tag :value="analysisLabel(lab.response.provider.analysisStatus)" :severity="analysisSeverity(lab.response.provider.analysisStatus)" /><Tag value="Thử nghiệm · không lưu lịch sử" severity="secondary" /><Tag v-if="lab.response.decision.priorityLevel" :value="priorityLabel(lab.response.decision.priorityLevel)" :severity="prioritySeverity(lab.response.decision.priorityLevel)" /></div>
      <Message v-if="lab.response.provider.errorCode" severity="warn" :closable="false">{{ providerError(lab.response.provider.errorCode) }} · {{ lab.response.provider.errorCode }}. Chưa có kết luận AI.</Message>
      <dl><div><dt>Model trả kết quả</dt><dd>{{ lab.response.provider.model ?? 'Chưa có phản hồi hợp lệ' }}</dd></div><div><dt>Gợi ý AI</dt><dd>{{ actionLabel(lab.response.decision.recommendedAction) }}</dd></div><div><dt>Điểm tổng hợp Cirvia</dt><dd>{{ score(lab.response.decision.riskPriorityScore) }}</dd></div><div><dt>Bộ quy tắc</dt><dd>{{ lab.response.decision.ruleVersion }}</dd></div><div><dt>Thời gian</dt><dd>{{ contentDate(lab.response.evaluatedAt) }}</dd></div><div><dt>HTTP attempts được adapter xác nhận</dt><dd>{{ lab.response.provider.errorCode === 'PROVIDER_FAILURE' ? 'Chưa xác nhận' : lab.response.provider.attempts }}</dd></div></dl>
      <p class="lab-note">Điểm 0–1 là tín hiệu model, không phải xác suất vi phạm hay độ chính xác đã kiểm chứng. Điểm tổng hợp chưa được hiệu chỉnh khi hiển thị “Không áp dụng”. AI chỉ hỗ trợ Admin.</p>
      <DataTable v-if="rows.length" :value="rows" data-key="name" size="small" aria-label="Kết quả Test Lab theo nhóm"><Column header="Nhóm"><template #body="{ data }">{{ categoryLabel(data.name) }}</template></Column><Column header="Cờ"><template #body="{ data }">{{ data.flag === null ? 'Chưa xác định' : data.flag ? 'Có' : 'Không' }}</template></Column><Column header="Tín hiệu gốc (0–1)"><template #body="{ data }">{{ probability(data.score) }}</template></Column></DataTable>
      <ul><li v-for="reason in lab.response.decision.reasonCodes" :key="reason">{{ reasonLabel(reason) }}</li></ul>
      <small>Cùng văn bản và mã yêu cầu được dùng lại kết quả trong cache 15 phút của tiến trình; cache bị xóa khi Backend khởi động lại. Không phải cam kết lưu lịch sử hay exactly-once.</small>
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
import Tag from 'primevue/tag'
import Textarea from 'primevue/textarea'
import { contentDate } from '@/shared/utils/content-format'
import { useModerationLab } from '../../application/use-moderation-lab'
import { actionLabel, analysisLabel, analysisSeverity, categoryLabel, priorityLabel, prioritySeverity, probability, providerError, reasonLabel, score } from '../moderation-format'
const lab = useModerationLab()
const rows = computed(() => lab.response ? Object.entries(lab.response.provider.categoryFlags).map(([name, flag]) => ({ name, flag, score: lab.response!.provider.categoryScores[name] })) : [])
onBeforeUnmount(() => lab.clear())
</script>
<style scoped>
.lab-panel, .lab-form, .lab-result { display: grid; gap: 16px; min-width: 0; }
.lab-panel { padding: 24px; }
.lab-panel p, .lab-note { font-size: 13px; line-height: 1.7; }
.lab-form textarea { width: 100%; resize: vertical; }
.lab-consent, .lab-actions, .lab-tags { display: flex; gap: 10px; align-items: center; flex-wrap: wrap; }
.lab-consent { align-items: flex-start; flex-wrap: nowrap; }
.lab-consent label { font-size: 13px; }
small, dt { color: var(--text-muted); font-size: 12px; line-height: 1.6; }
dl { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; margin: 0; }
dd { margin: 6px 0 0; overflow-wrap: anywhere; font-size: 13px; }
ul { padding-left: 20px; font-size: 13px; line-height: 1.8; }
@media (max-width: 767px) { .lab-panel { padding: 16px; } dl { grid-template-columns: 1fr; } }
</style>
