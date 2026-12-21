<template>
  <section class="admin-page"><PageHeader title="Khiếu nại nội dung" title-id="appeals-title" subtitle="Xem xét quyết định ẩn và khôi phục nội dung gốc." />
    <div class="surface appeal-surface"><Select v-model="s.status" :options="statuses" option-label="label" option-value="value" :disabled="s.busy" @update:model-value="s.list(0)" /><Button label="Làm mới" text :loading="s.busy" @click="s.list(s.appeals?.number??0)" />
      <Message v-if="s.error" severity="error" :closable="false">{{s.error}}</Message><ProgressBar v-if="s.busy" mode="indeterminate" style="height:4px" />
      <DataTable :value="s.appeals?.content??[]" data-key="appeal.id"><template #empty>Chưa có khiếu nại trong bộ lọc này.</template><Column header="Mã"><template #body="{data}">#{{data.appeal.id}}</template></Column><Column header="Chủ nội dung"><template #body="{data}">#{{data.ownerId}}</template></Column><Column header="Lý do khiếu nại"><template #body="{data}">{{data.appeal.reason}}</template></Column><Column header="Trạng thái"><template #body="{data}">{{statusLabel(data.appeal.status)}}</template></Column><Column header="Thao tác"><template #body="{data}"><Button label="Xem xét" text @click="open(data)" /></template></Column></DataTable>
      <Paginator :rows="10" :total-records="s.appeals?.totalElements??0" :first="(s.appeals?.number??0)*10" @page="s.list($event.page)" />
    </div>
    <Dialog :visible="!!selected" modal header="Xem xét khiếu nại" :style="{width:'44rem'}" :breakpoints="{'800px':'94vw'}" :closable="!s.busy" @update:visible="selected=null"><template v-if="selected">
      <p>{{selected.appeal.decision.targetType==='POST'?'Bài viết':'Bình luận'}} #{{selected.appeal.decision.targetId}} · Chủ #{{selected.ownerId}}</p><h3>Quyết định gốc</h3><p>{{selected.appeal.decision.reason}}</p><h3>Nội dung của chủ sở hữu</h3><p class="source">{{selected.appeal.decision.ownText??'Nội dung đã xóa, không thể khôi phục.'}}</p><h3>Khiếu nại</h3><p>{{selected.appeal.reason}}</p>
      <Message v-if="s.error" severity="error" :closable="false">{{s.error}}</Message>
      <template v-if="selected.appeal.status==='SUBMITTED'"><p>Chấp nhận sẽ khôi phục đúng nội dung gốc trong cùng giao dịch. Nếu nguồn/parent không còn hợp lệ, máy chủ từ chối.</p><div class="field"><label for="appeal-reason">Lý do kết quả gửi người dùng</label><Textarea id="appeal-reason" v-model="s.reason" maxlength="1000" rows="3" :disabled="s.busy" /></div><div class="field"><label for="appeal-note">Ghi chú nội bộ</label><Textarea id="appeal-note" v-model="s.note" maxlength="1000" rows="2" :disabled="s.busy" /></div></template>
      <h3>Audit</h3><article v-for="event in selected.events" :key="event.id"><p>{{statusLabel(event.after)}} · {{contentDate(event.createdAt)}} · #{{event.actorId}}</p><p>{{event.reason}}</p><small v-if="event.privateNote">Nội bộ: {{event.privateNote}}</small></article>
    </template><template #footer><Button label="Đóng" outlined severity="secondary" :disabled="s.busy" @click="selected=null" /><template v-if="selected?.appeal.status==='SUBMITTED'"><Button label="Từ chối" severity="danger" :disabled="s.busy||!s.reason.trim()" @click="review('REJECTED')" /><Button label="Chấp nhận và khôi phục" :disabled="s.busy||!s.reason.trim()" @click="review('ACCEPTED')" /></template></template></Dialog>
  </section>
</template>
<script setup lang="ts">
import {onMounted,onBeforeUnmount,shallowRef} from 'vue'
import Button from 'primevue/button'
import Dialog from 'primevue/dialog'
import Select from 'primevue/select'
import Textarea from 'primevue/textarea'
import Message from 'primevue/message'
import DataTable from 'primevue/datatable'
import Column from 'primevue/column'
import Paginator from 'primevue/paginator'
import ProgressBar from 'primevue/progressbar'
import PageHeader from '@/shared/components/PageHeader.vue'
import {contentDate} from '@/shared/utils/content-format'
import {useAppeals} from '@/features/enforcement/application/use-enforcement'
import type {Appeal} from '@/features/enforcement/domain/enforcement'
const s=useAppeals(),selected=shallowRef<Appeal|null>(null)
const statuses=[{value:'SUBMITTED',label:'Chờ xử lý'},{value:'ACCEPTED',label:'Đã chấp nhận'},{value:'REJECTED',label:'Đã từ chối'},{value:'',label:'Tất cả'}]
const statusLabel=(v:string)=>statuses.find(x=>x.value===v)?.label??v
function open(a:Appeal){selected.value=a;s.reason=s.note=s.error=''}
async function review(outcome:string){if(selected.value&&await s.review(selected.value,outcome))selected.value=null}
onMounted(()=>s.list());onBeforeUnmount(()=>s.clear())
</script>
<style scoped>.appeal-surface{padding:24px}.source{padding:16px;background:var(--bg-color);border-radius:10px}p{white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.6}.field{margin:16px 0}</style>
