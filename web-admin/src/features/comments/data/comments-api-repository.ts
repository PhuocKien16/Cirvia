import { httpClient } from '@/core/http/client'
import type { ContentQuery, ContentRepository } from '@/shared/domain/content-page'
import { apiOnly, contentParams, invalid, parseContentPage, parseContentRow, positive, record, requireContentSuccess, supportsContentDelete } from '@/shared/data/content-api'
import type { CommentRecord } from '../domain/comment'
export function parseComment(value: unknown): CommentRecord {
  const base = parseContentRow(value)
  if (!record(value) || !positive(value.postId) || (value.parentCommentId != null && !positive(value.parentCommentId))) return invalid()
  return { ...base, postId: value.postId, parentCommentId: (value.parentCommentId as number | null) ?? null }
}
export class CommentsApiRepository implements ContentRepository<CommentRecord> {
  async list(query: ContentQuery) {
    apiOnly()
    const response = await httpClient.get<unknown>('/admin/comments', { params: contentParams(query), validateStatus: () => true })
    requireContentSuccess(response)
    return parseContentPage(response.data, parseComment, query)
  }
  supportsDeletion() { return supportsContentDelete('/api/v1/admin/posts/{postId}/comments/{commentId}') }
  async remove(item: CommentRecord) {
    apiOnly()
    const response = await httpClient.delete(`/admin/posts/${item.postId}/comments/${item.id}`, { validateStatus: () => true })
    requireContentSuccess(response)
    if (response.status !== 204) invalid()
  }
}
