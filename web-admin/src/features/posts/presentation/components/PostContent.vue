<template>
  <article aria-label="Nội dung bài viết">
    <header class="post-content-author"><UserAvatar :user="{ displayName: post.authorDisplayName, avatarId: post.authorAvatarId }" /><div class="post-author-text"><strong>{{ post.authorDisplayName || 'Chưa có tên hiển thị' }}</strong><p>{{ contentDate(post.createdAt) }} · Bài #{{ post.id }}</p></div><Tag :value="visibilityLabel(post.visibility)" :severity="post.visibility === 'PUBLISHED' ? 'success' : post.visibility === 'HIDDEN' ? 'warn' : 'secondary'" /></header>
    <p v-if="post.locationName" class="post-location"><i class="pi pi-map-marker" aria-hidden="true" /> {{ post.locationName }}</p>
    <p class="post-full-text">{{ post.text }}</p>
    <ContentMedia :urls="postImages(post)" />
    <p class="post-engagement">{{ post.likeCount.toLocaleString('vi-VN') }} lượt thích · {{ post.commentCount.toLocaleString('vi-VN') }} bình luận</p>
  </article>
</template>
<script setup lang="ts">
import Tag from 'primevue/tag'
import UserAvatar from '@/shared/components/UserAvatar.vue'
import ContentMedia from '@/shared/components/ContentMedia.vue'
import { contentDate, visibilityLabel } from '@/shared/utils/content-format'
import { postImages, type PostRecord } from '../../domain/post'
defineProps<{ post: PostRecord }>()
</script>
<style scoped>
.post-content-author { display: flex; align-items: center; flex-wrap: wrap; gap: 12px; margin-bottom: 20px; }
.post-author-text { flex: 1; min-width: 0; overflow-wrap: anywhere; }
.post-content-author p, .post-location, .post-engagement { color: var(--text-muted); font-size: 13px; }
.post-full-text { white-space: pre-wrap; overflow-wrap: anywhere; line-height: 1.75; font-size: 15px; }
.post-location { margin-bottom: 14px; }
.post-engagement { margin-top: 20px; }
</style>
