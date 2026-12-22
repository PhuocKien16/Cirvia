export const actions = {
  ACCOUNT_LOCK: 'Khóa tài khoản', ACCOUNT_UNLOCK: 'Mở khóa tài khoản',
  CONTENT_HIDE: 'Ẩn nội dung', CONTENT_RESTORE: 'Khôi phục nội dung',
  CONTENT_DELETE_REQUEST: 'Yêu cầu xóa', CONTENT_DELETE_CANCEL: 'Hủy yêu cầu xóa',
  CONTENT_SOFT_DELETE: 'Xóa mềm', REPORT_REVIEW: 'Xem xét báo cáo',
  REPORT_RESOLVE: 'Giải quyết báo cáo', REPORT_DISMISS: 'Bác bỏ báo cáo',
  APPEAL_ACCEPT: 'Chấp nhận khiếu nại', APPEAL_REJECT: 'Từ chối khiếu nại',
  MODERATION_REANALYZE: 'Yêu cầu phân tích lại'
}

export const targets = {
  USER: 'Tài khoản', POST: 'Bài viết', COMMENT: 'Bình luận',
  REPORT: 'Báo cáo', APPEAL: 'Khiếu nại', MODERATION_JOB: 'Tác vụ AI'
}

export interface AuditEvent {
  eventKey: string
  auditId: number | null
  eventSource: string
  actorId: number
  actor: { id: number; displayName: string; avatarId: string | null } | null
  actionType: keyof typeof actions
  targetType: keyof typeof targets
  targetId: number
  previousState: string | null
  newState: string | null
  reason: string | null
  relatedType: string | null
  relatedId: number | null
  correlationId: string | null
  occurredAt: string
}

export interface AuditQuery {
  q?: string
  actionType?: AuditEvent['actionType']
  targetType?: AuditEvent['targetType']
  actorId?: string
  from?: string
  to?: string
  page: number
  size: number
}

export interface AuditPage {
  content: AuditEvent[]
  number: number
  size: number
  totalElements: number
  totalPages: number
}

export interface AuditRepository {
  list(query: AuditQuery): Promise<AuditPage>
  detail(key: string): Promise<AuditEvent>
}
