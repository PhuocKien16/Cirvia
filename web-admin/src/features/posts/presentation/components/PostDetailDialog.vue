<template>
  <AdminDetailDrawer :visible="state.id !== null" title="Chi tiết bài viết" @update:visible="state.close">
    <div v-if="state.loading" class="loading-rows" role="status" aria-label="Đang tải bài viết"><Skeleton height="3rem" /><Skeleton height="8rem" /></div>
    <AdminLoadError v-else-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="state.id && state.open(state.id)" />
    <PostContent v-else-if="state.post" :post="state.post" />
    <div class="admin-filter-row"><Button label="Đóng" outlined severity="secondary" @click="state.close" /><Button v-if="state.post" label="Xem bình luận" icon="pi pi-comments" @click="comments" /></div>
  </AdminDetailDrawer>
</template>
<script setup lang="ts">
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import { useRouter } from 'vue-router'
import Button from 'primevue/button'
import Skeleton from 'primevue/skeleton'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PostContent from './PostContent.vue'
import { usePostDetail } from '../../application/use-post-detail'
const state = usePostDetail(), router = useRouter()
function comments() { const id = state.id; state.close(); router.push({ name: 'comments', query: { postId: id } }) }
</script>
