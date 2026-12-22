<template>
  <section class="admin-page" aria-labelledby="posts-title">
    <PageHeader eyebrow="Quản lý cộng đồng" title="Bài viết" title-id="posts-title" subtitle="Tra cứu và quản lý nội dung trong cộng đồng.">
    <template #actions>
      <Button label="Làm mới" outlined severity="secondary" :loading="state.loading" :disabled="state.mutating" @click="state.load(query, true)">
        <template #icon><AdminIcon name="refresh" :size="15" /></template>
      </Button>
    </template></PageHeader>
    <AdminLoadError v-if="state.error" :message="state.error" :needs-login="state.needsLogin" @retry="state.load(query, true)" />
    <Message v-if="notice" severity="success" closable @close="notice = ''">{{ notice }}</Message>
    <Message v-if="state.loaded && !state.canDelete" severity="info" :closable="false">Chức năng xóa chưa khả dụng. Bạn vẫn có thể xem và tìm kiếm bài viết.</Message>
    <ContentTable kind="posts" :items="state.items" :query="query" :total="state.total" :loading="state.loading" :loaded="state.loaded" :busy="state.mutating" :can-delete="state.canDelete" @query="update" @detail="detail.open($event.id)" @enforce="enforcement.open({type: 'POST', id: $event.id, postId: $event.id})" @remove="prepare" @comments="openComments" />
    <PostDetailDialog />
    <EnforcementDialog @changed="state.load(query, true)" />
    <ContentDeleteDialog :target="target" kind="posts" :busy="state.mutating" :error="state.mutationError" @cancel="cancel" @confirm="confirm" />
  </section>
</template>
<script setup lang="ts">
import AdminIcon from '@/shared/components/AdminIcon.vue'
import { onBeforeUnmount, ref, shallowRef, watch } from 'vue'
import { useRouter } from 'vue-router'
import Button from 'primevue/button'
import Message from 'primevue/message'
import ContentTable from '@/shared/components/ContentTable.vue'
import ContentDeleteDialog from '@/shared/components/ContentDeleteDialog.vue'
import AdminLoadError from '@/shared/components/AdminLoadError.vue'
import PageHeader from '@/shared/components/PageHeader.vue'
import type { ContentRow } from '@/shared/domain/content-page'
import { useContentRoute } from '@/shared/application/content-route'
import { usePosts } from '../../application/use-posts'
import { usePostDetail } from '../../application/use-post-detail'
import type { PostRecord } from '../../domain/post'
import PostDetailDialog from '../components/PostDetailDialog.vue'
import EnforcementDialog from '@/features/enforcement/presentation/EnforcementDialog.vue'
import { useEnforcement } from '@/features/enforcement/application/use-enforcement'
const enforcement = useEnforcement()
const state = usePosts(), detail = usePostDetail(), router = useRouter(), { query, update } = useContentRoute()
const target = shallowRef<PostRecord | null>(null), notice = ref('')
watch(query, value => { target.value = null; detail.close(); state.load(value) }, { immediate: true })
watch(() => state.loaded, value => { if (!value) { target.value = null; detail.close() } })
watch(() => state.loaded, value => { if (value && state.params.page !== query.value.page) update(state.params) })
function prepare(item: ContentRow) { if (!state.loading && !state.mutating && state.canDelete && item.visibility !== 'DELETED') { target.value = item as PostRecord; state.mutationError = null } }
function cancel() { if (!state.mutating) target.value = null }
async function confirm() { const item = target.value; if (item && await state.remove(item)) { target.value = null; notice.value = `Đã xóa bài viết #${item.id}.` } }
function openComments(id: number) { router.push({ name: 'comments', query: { postId: id } }) }
onBeforeUnmount(() => detail.close())
</script>
