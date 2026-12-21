import { defineStore } from 'pinia'
import { AppError } from '@/core/errors/app-error'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { PostsApiRepository } from '@/features/posts/data/posts-api-repository'
import { createPostDetailState } from '@/features/posts/application/post-detail-state'
import type { PostRecord } from '@/features/posts/domain/post'
import type { Ref } from 'vue'
export const unavailableContent = 'Nội dung không còn khả dụng'
export function createReportedPost(repository: { detail(id: number): Promise<PostRecord> }, session: Readonly<Ref<string | null>>) {
  return createPostDetailState({ detail: async id => {
    try {
      const post = await repository.detail(id)
      if (post.visibility === 'DELETED') throw new AppError(unavailableContent, 'CONTENT_UNAVAILABLE')
      return post
    } catch (failure) {
      if (failure instanceof AppError && failure.code === 'NOT_FOUND') throw new AppError(unavailableContent, 'CONTENT_UNAVAILABLE')
      throw failure
    }
  } }, session)
}
export const useReportedPost = defineStore('reported-post', () => createReportedPost(new PostsApiRepository(), adminContentSession()))
