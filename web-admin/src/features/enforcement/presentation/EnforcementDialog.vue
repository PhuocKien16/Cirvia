<template>
  <Dialog :visible="!!s.target" modal header="Quyết định kiểm duyệt" :style="{width:'46rem'}" :breakpoints="{'800px':'94vw'}" :closable="!s.busy" :close-on-escape="!s.busy" @update:visible="s.clear">
    <ProgressBar v-if="s.busy" mode="indeterminate" style="height:4px" />
    <Message v-if="s.error" severity="error" :closable="false">{{s.error}} <Button v-if="!s.busy && s.target" label="Tải trạng thái mới" text @click="s.open(s.target)" /></Message>
    <template v-if="s.current">
      <p>Nội dung: {{s.current.ownVisibility}} · Hiển thị: {{s.current.effectiveVisibility}} · Phiên bản {{s.current.revision}}</p>
      <Message severity="info" :closable="false">Quản trị viên xác nhận quyết định. AI chỉ hỗ trợ đánh giá. Xóa mềm vẫn giữ lại dữ liệu.</Message>
      <p v-if="s.current.deletionEligibleAt">Mốc sớm nhất để xóa mềm: {{contentDate(s.current.deletionEligibleAt)}}</p>
      <div class="field"><label for="enforcement-action">Thao tác</label><Select input-id="enforcement-action" v-model="s.action" :options="actions" option-label="label" option-value="value" :disabled="s.busy" /></div>
      <div class="field"><label for="enforcement-reason">Lý do gửi chủ nội dung (bắt buộc)</label><Textarea id="enforcement-reason" v-model="s.reason" rows="3" maxlength="1000" :disabled="s.busy" /></div>
      <div class="field"><label for="enforcement-note">Ghi chú nội bộ Admin</label><Textarea id="enforcement-note" v-model="s.note" rows="2" maxlength="1000" :disabled="s.busy" /></div>
      <div v-if="s.action==='SOFT_DELETE'" class="field"><label for="delete-confirm">Nhập SOFT_DELETE để xác nhận. Máy chủ kiểm tra đủ 30 ngày và không còn khiếu nại chờ.</label><InputText id="delete-confirm" v-model="s.confirmation" :disabled="s.busy" /></div>
      <h3>Lịch sử quyết định</h3><p v-if="!s.history?.content.length">Chưa có quyết định.</p>
      <article v-for="h in s.history?.content" :key="h.decision.id"><strong>{{actionLabels[h.decision.action]}} · #{{h.decision.id}}</strong><p>{{h.decision.reason}}</p><small>Admin #{{h.decision.actorId}} · {{contentDate(h.decision.createdAt)}}</small><p v-if="h.decision.privateNote">Nội bộ: {{h.decision.privateNote}}</p></article>
      <Paginator v-if="s.history && s.history.totalPages>1" :rows="10" :total-records="s.history.totalElements" :first="s.history.number*10" @page="s.historyPage($event.page)" />
    </template>
    <template #footer><Button label="Đóng" outlined severity="secondary" :disabled="s.busy" @click="s.clear" /><Button label="Xác nhận quyết định" :loading="s.busy" :disabled="!s.current || !s.action || !s.reason.trim() || (s.action==='SOFT_DELETE' && s.confirmation!=='SOFT_DELETE')" @click="submit" /></template>
  </Dialog>
</template>
<script setup lang="ts">
import {computed} from 'vue'
import Dialog from 'primevue/dialog'
import Button from 'primevue/button'
import Message from 'primevue/message'
import Select from 'primevue/select'
import Textarea from 'primevue/textarea'
import InputText from 'primevue/inputtext'
import Paginator from 'primevue/paginator'
import ProgressBar from 'primevue/progressbar'
import {contentDate} from '@/shared/utils/content-format'
import {useEnforcement} from '../application/use-enforcement'
import {actionLabels} from '../domain/enforcement'
const s=useEnforcement(),emit=defineEmits<{changed:[]}>()
const actions=computed(()=>{const c=s.current;if(!c||c.ownVisibility==='DELETED')return [];const keys=c.ownVisibility==='PUBLISHED'?['HIDE']:c.activeHideDecisionId?['RESTORE',...(c.deletionState==='REQUESTED'?['CANCEL_DELETE','SOFT_DELETE']:['REQUEST_DELETE'])]:[];return keys.map(value=>({value,label:actionLabels[value]}))})
async function submit(){if(await s.submit())emit('changed')}
</script>
<style scoped>.field{margin:16px 0}article{padding:12px 0;border-bottom:1px solid var(--border-color)}p{white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.6}small{color:var(--text-muted)}</style>
