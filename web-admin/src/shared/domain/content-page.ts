import type { ContentVisibility } from '@/features/posts/domain/post'
export interface ContentRow {
  id: number
  authorId: number
  authorDisplayName: string
  authorAvatarId: string | null
  text: string
  visibility: ContentVisibility
  createdAt: string | null
}
export interface ContentQuery { page: number; size: number; q: string; visibility: ContentVisibility | null; postId?: number }
export interface ContentPage<T> { content: T[]; totalElements: number; totalPages: number; number: number; size: number }
export interface ContentRepository<T extends ContentRow> {
  list(query: ContentQuery): Promise<ContentPage<T>>
  supportsDeletion(): Promise<boolean>
  remove(item: T): Promise<void>
}
