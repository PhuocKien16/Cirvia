import type { ContentRow } from '@/shared/domain/content-page'
export interface CommentRecord extends ContentRow { postId: number; parentCommentId: number | null }
