export interface Page<T> {
  content: T[]
  totalElements: number
  totalPages: number
  number: number
  size: number
}

export interface Target {
  type: 'POST' | 'COMMENT'
  id: number
  postId: number
  reportId?: number
}

export interface Case {
  ownVisibility: string
  effectiveVisibility: string
  revision: number
  activeHideDecisionId: number | null
  deletionState: string
  deletionEligibleAt: string | null
}

export interface Decision {
  id: number
  action: string
  reason: string
  privateNote: string | null
  actorId: number
  createdAt: string
}

export interface AdminDecision {
  decision: Decision
  targetType: string
  targetId: number
  postId: number
  ownerId: number
}

export interface AppealUserSummary {
  id: number
  displayName: string
  email: string
  avatarId: string | null
}

export interface AppealStatistics {
  total: number
  SUBMITTED: number
  ACCEPTED: number
  REJECTED: number
}

export interface AppealFilter {
  targetType?: '' | 'POST' | 'COMMENT'
  q?: string
  size?: number
}

export interface AppealEvent {
  id: number
  before?: string | null
  after: string
  reason: string
  privateNote: string | null
  restorationDecisionId?: number | null
  actorId: number
  createdAt: string
}

export interface Appeal {
  appeal: {
    id: number
    decisionId?: number
    reason: string
    status: string
    revision: number
    reviewReason: string | null
    createdAt: string
    reviewedAt?: string | null
    decision: {
      id: number
      action?: string
      reason: string
      createdAt?: string
      targetType: string
      targetId: number
      postId: number
      currentOwnVisibility?: string
      ownText: string | null
      imageUrls?: string[]
      currentEffectiveVisibility: string
      deletionState?: string
      deletionEligibleAt?: string | null
    }
  }
  ownerId: number
  reviewerId: number | null
  events: AppealEvent[]
  owner?: AppealUserSummary | null
  reviewer?: AppealUserSummary | null
  actors?: Record<number, AppealUserSummary>
}

export interface Command {
  commandKey: string
  action: string
  expectedRevision: number
  reason: string
  privateNote?: string
  sourceReportId?: number
  confirmation?: string
}

export interface EnforcementRepository {
  current(target: Target): Promise<Case>
  history(target: Target, page: number): Promise<Page<AdminDecision>>
  act(target: Target, command: Command): Promise<unknown>
  appeals(status: string, page: number, filter?: AppealFilter): Promise<Page<Appeal>>
  appealStatistics?(): Promise<AppealStatistics>
  review(
    id: number,
    command: {
      commandKey: string
      expectedRevision: number
      outcome: string
      reason: string
      privateNote: string
    }
  ): Promise<Appeal>
}

export const actionLabels: Record<string, string> = {
  HIDE: 'Ẩn nội dung',
  RESTORE: 'Khôi phục',
  REQUEST_DELETE: 'Chờ xóa (tối thiểu 30 ngày)',
  CANCEL_DELETE: 'Hủy chờ xóa',
  SOFT_DELETE: 'Xóa mềm'
}
