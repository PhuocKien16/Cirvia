<template>
  <Dialog :visible="!!target" modal :header="kind === 'posts' ? 'Xóa bài viết?' : 'Xóa bình luận?'" :style="{ width: '32rem' }" :breakpoints="{ '600px': '94vw' }" :closable="!busy" :close-on-escape="!busy" @update:visible="$emit('cancel')">
    <template v-if="target"><p class="confirm-copy">{{ kind === 'posts' ? 'Bài viết sẽ không còn hiển thị với người dùng. Thao tác này không xóa ảnh lưu trữ, lượt thích hoặc bình luận liên quan.' : 'Bình luận và các trả lời trực tiếp đang hiển thị sẽ được đánh dấu đã xóa. Các bình luận khác được giữ nguyên.' }} Không có thao tác khôi phục trong màn hình này.</p><div class="confirm-account content-delete-summary"><strong>{{ kind === 'posts' ? 'Bài viết' : 'Bình luận' }} #{{ target.id }} · {{ target.authorDisplayName }}</strong><p>{{ target.text }}</p></div><Message v-if="error" severity="error" :closable="false">{{ error }}</Message></template>
    <template #footer><Button label="Hủy" outlined severity="secondary" :disabled="busy" @click="$emit('cancel')" /><Button label="Xác nhận xóa" icon="pi pi-trash" severity="danger" :loading="busy" :disabled="busy" @click="$emit('confirm')" /></template>
  </Dialog>
</template>
<script setup lang="ts">
import Dialog from 'primevue/dialog'
import Button from 'primevue/button'
import Message from 'primevue/message'
import type { ContentRow } from '@/shared/domain/content-page'
defineProps<{ target: ContentRow | null; kind: 'posts' | 'comments'; busy: boolean; error: string | null }>()
defineEmits<{ cancel: []; confirm: [] }>()
</script>
<style scoped>.content-delete-summary p { white-space: pre-wrap; overflow-wrap: anywhere; max-height: 8rem; overflow-y: auto; font-size: 14px; }</style>
