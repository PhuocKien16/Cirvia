<template>
  <div class="surface content-surface" :aria-busy="loading">
    <div class="table-heading"><h2>{{ kind === 'posts' ? 'Danh sách bài viết' : 'Danh sách bình luận' }}</h2><span v-if="loaded" class="count-chip">{{ total.toLocaleString('vi-VN') }} {{ kind === 'posts' ? 'bài viết' : 'bình luận' }}</span></div>
    <form class="content-filters admin-filter-row" @submit.prevent="apply">
      <div class="field content-search"><label :for="`${kind}-query`">Tìm nội dung hoặc tác giả</label><span class="search-input"><span class="search-leading-icon"><AdminIcon name="search" :size="15" /></span><InputText :id="`${kind}-query`" v-model="keyword" type="search" maxlength="120" placeholder="Nhập nội dung hoặc tên tác giả" :disabled="busy || loading" /></span></div>
      <div class="field"><label :for="`${kind}-status`">Trạng thái</label><Select :input-id="`${kind}-status`" v-model="visibility" :options="visibilityOptions" option-label="label" option-value="value" placeholder="Tất cả trạng thái" :disabled="busy || loading" /></div>
      <div v-if="kind === 'comments'" class="field content-post-filter"><label for="comments-post">Mã bài viết</label><InputText id="comments-post" v-model="postId" inputmode="numeric" placeholder="Tất cả bài" :disabled="busy || loading" /></div>
      <Button type="submit" label="Tìm kiếm" :disabled="busy || loading">
        <template #icon><AdminIcon name="search" :size="14" /></template>
      </Button>
      <Button v-if="query.q || query.visibility || query.postId" label="Xóa bộ lọc" text :disabled="busy || loading" @click="$emit('query', { page: 0, size: query.size, q: '', visibility: null })" />
    </form>
    <Message v-if="formError" severity="error" :closable="false" class="filter-error">{{ formError }}</Message>
    <p class="result-count" aria-live="polite">{{ loaded ? `${total.toLocaleString('vi-VN')} kết quả · Trang ${query.page + 1}` : loading ? 'Đang tải nội dung…' : 'Chưa tải được nội dung' }}</p>
    <div v-if="loading" class="loading-rows" role="status" aria-label="Đang tải nội dung"><Skeleton v-for="index in 4" :key="index" height="4rem" /></div>
    <template v-else-if="loaded">
      <DataTable class="content-table" :value="items" data-key="id" :row-hover="true" :table-style="{ minWidth: '52rem', width: '100%' }" :aria-label="kind === 'posts' ? 'Danh sách bài viết' : 'Danh sách bình luận'">
        <template #empty>
          <AdminEmptyState :icon="kind" title="Không có nội dung phù hợp" description="Thử từ khóa hoặc bộ lọc khác." />
        </template>
        <Column field="id" header="ID" />
        <Column header="Tác giả"><template #body="{ data }"><div class="content-author"><UserAvatar :user="{ displayName: data.authorDisplayName, avatarId: data.authorAvatarId }" /><span><strong>{{ data.authorDisplayName || 'Chưa có tên hiển thị' }}</strong><small>ID {{ data.authorId }}</small></span></div></template></Column>
        <Column header="Nội dung"><template #body="{ data }"><div class="content-preview"><ContentThumbnail v-if="kind === 'posts' && imageCount(data)" :url="firstImage(data)" :alt="`Ảnh đầu tiên của bài viết #${data.id}`" /><div><button class="content-excerpt" :aria-label="`Xem chi tiết ${kind === 'posts' ? 'bài viết' : 'bình luận'} ${data.id}`" @click="$emit('detail', data)">{{ data.text || 'Xem nội dung' }}</button><span v-if="kind === 'posts' && imageCount(data)" class="content-hint"><i class="pi pi-images" aria-hidden="true" /> {{ imageCount(data) }} ảnh</span><span v-if="kind === 'comments' && data.parentCommentId" class="content-hint">Trả lời #{{ data.parentCommentId }}</span></div></div></template></Column>
        <Column v-if="kind === 'comments'" header="Bài viết"><template #body="{ data }"><Button :label="`#${data.postId}`" text size="small" :aria-label="`Xem bài viết ${data.postId}`" @click="$emit('post', data.postId)" /></template></Column>
        <Column header="Trạng thái"><template #body="{ data }"><ContentStatus :value="data.visibility" /></template></Column>
        <Column header="Ngày tạo"><template #body="{ data }"><span class="content-date">{{ contentDate(data.createdAt) }}</span></template></Column>
        <Column header="Thao tác" body-class="actions-column"><template #body="{ data }"><RowActions :label="`Thao tác cho ${kind === 'posts' ? 'bài viết' : 'bình luận'} #${data.id}`" :items="contentActions(data)" /></template></Column>
      </DataTable>
      <Paginator :first="query.page * query.size" :rows="query.size" :total-records="total" :rows-per-page-options="[5, 10, 20, 50]" :template="'FirstPageLink PrevPageLink PageLinks NextPageLink LastPageLink RowsPerPageDropdown'" @page="$emit('query', { ...query, page: $event.page, size: $event.rows })" />
    </template>
  </div>
</template>
<script setup lang="ts">
import AdminEmptyState from './AdminEmptyState.vue'
import AdminIcon from './AdminIcon.vue'
import { ref, watch } from 'vue'
import Button from 'primevue/button'
import DataTable from 'primevue/datatable'
import Column from 'primevue/column'
import InputText from 'primevue/inputtext'
import Select from 'primevue/select'
import Message from 'primevue/message'
import Skeleton from 'primevue/skeleton'
import Paginator from 'primevue/paginator'
import UserAvatar from './UserAvatar.vue'
import ContentStatus from './ContentStatus.vue'
import ContentThumbnail from './ContentThumbnail.vue'
import RowActions from './RowActions.vue'
import type { MenuItem } from 'primevue/menuitem'
import type { ContentQuery, ContentRow } from '@/shared/domain/content-page'
import { contentDate, visibilityOptions } from '@/shared/utils/content-format'
import { postImages, type PostRecord } from '@/features/posts/domain/post'
const props = defineProps<{ kind: 'posts' | 'comments'; items: ContentRow[]; query: ContentQuery; total: number; loading: boolean; loaded: boolean; busy: boolean; canDelete: boolean }>()
const emit = defineEmits<{ query: [value: ContentQuery]; detail: [item: ContentRow]; enforce: [item: ContentRow]; remove: [item: ContentRow]; post: [id: number]; comments: [id: number] }>()
const keyword = ref(''), visibility = ref<ContentQuery['visibility']>(null), postId = ref(''), formError = ref('')
watch(() => props.query, value => { keyword.value = value.q; visibility.value = value.visibility; postId.value = value.postId?.toString() ?? ''; formError.value = '' }, { immediate: true })
function imageCount(item: ContentRow) { return 'media' in item ? postImages(item as PostRecord).length : 0 }
function firstImage(item: ContentRow) { return 'media' in item ? postImages(item as PostRecord)[0] : undefined }
function contentActions(item: ContentRow): MenuItem[] {
  return [
    { label: 'Chi tiết', icon: 'pi pi-eye', command: () => emit('detail', item) },
    { label: 'Quyết định kiểm duyệt', icon: 'pi pi-shield', disabled: props.busy, command: () => emit('enforce', item) },
    ...(props.kind === 'posts' ? [{ label: 'Xem bình luận', icon: 'pi pi-comments', command: () => emit('comments', item.id) }] : []),
    { separator: true },
    { label: item.visibility === 'DELETED' ? 'Nội dung đã xóa' : 'Xóa', icon: 'pi pi-trash', class: 'danger-menu-item',
      disabled: props.busy || props.loading || !props.canDelete || item.visibility === 'DELETED', command: () => emit('remove', item) }
  ]
}
function apply() {
  const post = postId.value.trim()
  if (props.kind === 'comments' && post && (!/^\d+$/.test(post) || !Number.isSafeInteger(Number(post)) || Number(post) < 1)) { formError.value = 'Mã bài viết phải là số nguyên dương.'; return }
  formError.value = ''
  emit('query', { page: 0, size: props.query.size, q: keyword.value.trim(), visibility: visibility.value, ...(props.kind === 'comments' && post ? { postId: Number(post) } : {}) })
}
</script>
<style scoped>
.content-surface { padding: 22px 22px 0; min-width: 0; }
.content-excerpt:hover, .content-excerpt:focus-visible { color: var(--primary-color); text-decoration: underline; }
.content-search { flex: 1; min-width: 210px; }
.content-filters .p-select { min-width: 180px; }
.content-post-filter { width: 130px; }
.filter-error { margin-top: 12px; }
.content-table { max-width: 100%; }
.content-table :deep(.p-datatable-table-container) { overflow-x: auto; }
.content-author { display: flex; gap: 10px; align-items: center; min-width: 150px; max-width: 200px; overflow-wrap: anywhere; }
.content-author span { min-width: 0; }
.content-author strong { font-size: 13px; }
.content-preview { display: flex; align-items: center; gap: 12px; }
.content-preview > div { min-width: 0; }
.content-author small, .content-hint { display: block; color: var(--text-muted); font-size: 12px; margin-top: 4px; }
.content-excerpt { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; border: 0; background: none; color: var(--text-color); text-align: left; cursor: pointer; line-height: 1.65; min-width: 160px; max-width: 350px; overflow-wrap: anywhere; font-size: 14px; }

.content-date { display: block; min-width: 100px; font-size: 12px; color: var(--text-muted); }
@media(max-width: 768px) { .content-surface { padding: 20px 16px 0; } .content-filters .field { flex: 1; } .content-search { min-width: 100%; } .content-post-filter { min-width: 100%; } }
</style>
