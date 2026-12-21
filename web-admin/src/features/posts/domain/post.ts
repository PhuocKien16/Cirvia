// Safe presentation projection of the existing PostResponseDto.
export type ContentVisibility = 'PUBLISHED' | 'HIDDEN' | 'DELETED'
export interface PostMedia {
  id: number | null
  type: 'IMAGE'
  url: string
  sortOrder: number
}
export interface PostRecord {
  id: number
  authorId: number
  authorDisplayName: string
  authorAvatarId: string | null
  text: string
  imageUrl: string | null
  media: PostMedia[]
  visibility: ContentVisibility
  createdAt: string | null
  locationName: string | null
  likeCount: number
  commentCount: number
}
export function postImages(post: Pick<PostRecord, 'media' | 'imageUrl'>): string[] {
  const urls = post.media.length
    ? [...post.media].sort((a, b) => a.sortOrder - b.sortOrder).map(item => item.url)
    : post.imageUrl ? [post.imageUrl] : []
  return [...new Set(urls)]
}
