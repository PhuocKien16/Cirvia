export interface Page<T> { content: T[]; totalElements: number; totalPages: number; number: number; size: number }
export interface Target { type: 'POST' | 'COMMENT'; id: number; postId: number; reportId?: number }
export interface Case { ownVisibility: string; effectiveVisibility: string; revision: number; activeHideDecisionId: number | null; deletionState: string; deletionEligibleAt: string | null }
export interface Decision { id: number; action: string; reason: string; privateNote: string | null; actorId: number; createdAt: string }
export interface AdminDecision { decision: Decision; targetType: string; targetId: number; postId: number; ownerId: number }
export interface Appeal { appeal: { id: number; reason: string; status: string; revision: number; reviewReason: string | null; createdAt: string; decision: { id: number; reason: string; targetType: string; targetId: number; postId: number; ownText: string | null; currentEffectiveVisibility: string } }; ownerId: number; reviewerId: number | null; events: { id: number; after: string; reason: string; privateNote: string | null; actorId: number; createdAt: string }[] }
export interface Command { commandKey: string; action: string; expectedRevision: number; reason: string; privateNote?: string; sourceReportId?: number; confirmation?: string }
export interface EnforcementRepository {
  current(target: Target): Promise<Case>
  history(target: Target, page: number): Promise<Page<AdminDecision>>
  act(target: Target, command: Command): Promise<unknown>
  appeals(status: string, page: number): Promise<Page<Appeal>>
  review(id: number, command: { commandKey: string; expectedRevision: number; outcome: string; reason: string; privateNote: string }): Promise<Appeal>
}
export const actionLabels: Record<string, string> = { HIDE: 'Ẩn nội dung', RESTORE: 'Khôi phục', REQUEST_DELETE: 'Chờ xóa (tối thiểu 30 ngày)', CANCEL_DELETE: 'Hủy chờ xóa', SOFT_DELETE: 'Xóa mềm' }
