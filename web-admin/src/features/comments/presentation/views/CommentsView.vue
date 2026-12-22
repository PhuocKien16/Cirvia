<template>
  <section class="admin-page" aria-labelledby="comments-title">
    <PageHeader eyebrow="Quản lý cộng đồng" title="Bình luận" title-id="comments-title" subtitle="Theo dõi bình luận và trả lời trong cộng đồng.">
    <template #actions>
      <Button label="Làm mới" outlined severity="secondary" :loading="state.loading" :disabled="state.mutating" @click="state.load(query, true)">
        <template #icon><AdminIcon name="refresh" :size="15" /></template>
      </Button>
    </template></PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="state.load(query, true)" />
    <Message v-if="notice" severity="success" closable @close="notice = ''">{{ notice }}</Message>
    <Message v-if="state.loaded && !state.canDelete" severity="info" :closable="false">Chức năng xóa chưa khả dụng. Bạn vẫn có thể xem và tìm kiếm bình luận.</Message>
    <ContentTable kind="comments" :items="state.items" :query="query" :total="state.total" :loading="state.loading" :loaded="state.loaded" :busy="state.mutating" :can-delete="state.canDelete" @query="update" @detail="selectedId = $event.id" @enforce="enforceComment" @remove="prepare" @post="openPost" />
    <AdminDetailDrawer :visible="!!selected" title="Chi tiết bình luận" @update:visible="selectedId = null">
      <template v-if="selected"><div class="comment-heading"><UserAvatar :user="{ displayName: selected.authorDisplayName, avatarId: selected.authorAvatarId }" /><div class="comment-author-text"><strong>{{ selected.authorDisplayName }}</strong><p class="supporting">{{ contentDate(selected.createdAt) }}</p></div><ContentStatus :value="selected.visibility" /></div><p class="comment-full-text content-quote">{{ selected.text }}</p><dl class="drawer-section user-detail"><dt>Mã bình luận</dt><dd>#{{ selected.id }}</dd><dt>Bài viết</dt><dd><Button :label="`Xem bài #${selected.postId}`" text @click="openPost(selected.postId)" /></dd><dt>Quan hệ</dt><dd>{{ selected.parentCommentId ? `Trả lời bình luận #${selected.parentCommentId}` : 'Bình luận gốc' }}</dd></dl><p class="supporting">Mở bài viết để xem đầy đủ nội dung và ảnh liên quan.</p></template>
      <div class="admin-filter-row"><Button label="Đóng" outlined severity="secondary" @click="selectedId = null" /><Button v-if="selected" label="Xóa bình luận" icon="pi pi-trash" severity="danger" :disabled="state.mutating || !state.canDelete || selected.visibility === 'DELETED'" @click="prepare(selected)" /></div>
    </AdminDetailDrawer>
    <PostDetailDialog />
    <EnforcementDialog @changed="state.load(query, true)" />
    <ContentDeleteDialog :target="target" kind="comments" :busy="state.mutating" :error="state.mutationError" @cancel="cancel" @confirm="confirm" />
  </section>
</template>
<script setup lang="ts">
import AdminDetailDrawer from '@/shared/components/AdminDetailDrawer.vue'
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { computed, onBeforeUnmount, ref, shallowRef, watch } from 'vue'
import Button from 'primevue/button'
import Message from 'primevue/message'
import ContentTable from '@/shared/components/ContentTable.vue'
import ContentStatus from '@/shared/components/ContentStatus.vue'
import ContentDeleteDialog from '@/shared/components/ContentDeleteDialog.vue'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import { useContentRoute } from '@/shared/application/content-route'
import type { ContentRow } from '@/shared/domain/content-page'
import { contentDate } from '@/shared/utils/content-format'
import PostDetailDialog from '@/features/posts/presentation/components/PostDetailDialog.vue'
import { usePostDetail } from '@/features/posts/application/use-post-detail'
import { useComments } from '../../application/use-comments'
import type { CommentRecord } from '../../domain/comment'
import EnforcementDialog from '@/features/enforcement/presentation/EnforcementDialog.vue'
import { useEnforcement } from '@/features/enforcement/application/use-enforcement'
const enforcement = useEnforcement()
const state = useComments(), detail = usePostDetail(), { query, update } = useContentRoute(true)
const selectedId = ref<number | null>(null), target = shallowRef<CommentRecord | null>(null), notice = ref('')
const selected = computed(() => state.items.find(item => item.id === selectedId.value) ?? null)
watch(query, value => { selectedId.value = null; target.value = null; detail.close(); state.load(value) }, { immediate: true })
watch(() => state.loaded, value => { if (!value) { selectedId.value = null; target.value = null; detail.close() } })
watch(() => state.loaded, value => { if (value && state.params.page !== query.value.page) update(state.params) })
function enforceComment(item: ContentRow) { const row=state.items.find(c=>c.id===item.id); if(row) enforcement.open({type:'COMMENT',id:row.id,postId:row.postId}) }
function prepare(item: ContentRow) { if (!state.loading && !state.mutating && state.canDelete && item.visibility !== 'DELETED') { selectedId.value = null; target.value = item as CommentRecord; state.mutationError = null } }
function cancel() { if (!state.mutating) target.value = null }
async function confirm() { const item = target.value; if (item && await state.remove(item)) { target.value = null; notice.value = `Đã xóa bình luận #${item.id} và các trả lời trực tiếp đang hiển thị.` } }
function openPost(id: number) { selectedId.value = null; detail.open(id) }
onBeforeUnmount(() => detail.close())
</script>
<style scoped>
.comment-heading { display: flex; align-items: center; flex-wrap: wrap; gap: 12px; margin-bottom: 20px; overflow-wrap: anywhere; }
.comment-author-text { flex: 1; min-width: 0; }
.comment-full-text { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.75; margin-bottom: 24px; }
</style>
