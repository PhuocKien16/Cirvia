import { httpClient } from '@/core/http/client'
import type { ContentQuery, ContentRepository } from '@/shared/domain/content-page'
import { apiOnly, contentParams, invalid, optionalText, parseContentPage, parseContentRow, record, requireContentSuccess, supportsContentDelete } from '@/shared/data/content-api'
import type { PostRecord, PostMedia } from '../domain/post'
export function parsePost(value: unknown): PostRecord {
  const base = parseContentRow(value)
  if (!record(value) || !Number.isSafeInteger(value.likeCount) || Number(value.likeCount) < 0 ||
    !Number.isSafeInteger(value.commentCount) || Number(value.commentCount) < 0 || (value.media != null && !Array.isArray(value.media))) return invalid()
  const media: PostMedia[] = (value.media ?? []).map((item: unknown) => {
    if (!record(item) || item.type !== 'IMAGE' || typeof item.url !== 'string' || !Number.isSafeInteger(item.sortOrder) || Number(item.sortOrder) < 0 ||
      (item.id != null && (!Number.isSafeInteger(item.id) || Number(item.id) < 1))) return invalid()
    return { id: (item.id as number | null) ?? null, type: 'IMAGE', url: item.url, sortOrder: Number(item.sortOrder) }
  })
  return { ...base, imageUrl: optionalText(value.imageUrl), media, locationName: optionalText(value.locationName), likeCount: Number(value.likeCount), commentCount: Number(value.commentCount) }
}
export class PostsApiRepository implements ContentRepository<PostRecord> {
  async list(query: ContentQuery) {
    apiOnly()
    const response = await httpClient.get<unknown>('/admin/posts', { params: contentParams(query), validateStatus: () => true })
    requireContentSuccess(response)
    return parseContentPage(response.data, parsePost, query)
  }
  async detail(id: number): Promise<PostRecord> {
    apiOnly()
    const response = await httpClient.get<unknown>(`/admin/posts/${id}`, { validateStatus: () => true })
    requireContentSuccess(response)
    const post = parsePost(response.data)
    return post.id === id ? post : invalid()
  }
  supportsDeletion() { return supportsContentDelete('/api/v1/admin/posts/{id}') }
  async remove(item: PostRecord) {
    apiOnly()
    const response = await httpClient.delete(`/admin/posts/${item.id}`, { validateStatus: () => true })
    requireContentSuccess(response)
    if (response.status !== 204) invalid()
  }
}
