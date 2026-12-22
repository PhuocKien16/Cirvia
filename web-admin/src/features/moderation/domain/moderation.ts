export type AnalysisStatus = 'COMPLETED' | 'FAILED' | 'UNAVAILABLE'
export type Priority = 'LOW' | 'MEDIUM' | 'HIGH'
export const sourceStates = ['CURRENT', 'EDITED', 'DELETED', 'PARENT_DELETED', 'UNAVAILABLE', 'ANALYSIS_SUPERSEDED'] as const
export type SourceState = typeof sourceStates[number]
export interface ModerationStatus {
  enabled: boolean; keyConfigured: boolean; model: string
  storageState: 'READY' | 'SCHEMA_MISSING' | 'DATABASE_UNAVAILABLE'
  observeOnly: true; rankingEnabled: boolean; ruleVersion: string; pendingInProcess: number
  persistencePending?: number; retrySupported?: boolean
}
export interface AnalysisSummary {
  id: number; jobId: number; targetType: 'POST' | 'COMMENT'; targetId: number
  postId: number | null; authorId: number | null; authorName: string | null; excerpt: string | null
  publicationStatus: 'PUBLISHED' | 'HIDDEN' | 'DELETED' | null; contentAvailable: boolean; sourceCurrent: boolean
  sourceState: SourceState
  analysisStatus: AnalysisStatus; providerFlagged: boolean | null
  recommendedAction: 'ALLOW' | 'WARNING' | 'REVIEW' | null; priorityLevel: Priority | null
  riskPriorityScore: number | null; highestCategoryScore: number | null; detectedCategories: string[]
  model: string | null; ruleVersion: string; evaluatedAt: string; validUntil: string | null
  errorCode: string | null; jobStatus: 'QUEUED' | 'PROCESSING' | 'COMPLETED' | 'FAILED' | 'SUPERSEDED'
  analysisAttempt?: number
}
export interface AnalysisDetail {
  analysis: AnalysisSummary; contentText: string | null; contentFingerprint: string; configuredModel: string
  redactionVersion: string; providerRequestId: string | null; providerAttempts: number
  categoryFlags: Record<string, boolean | null>; categoryScores: Record<string, number>
  categoryAppliedInputTypes: Record<string, string[]>; reasonCodes: string[]
}
export interface AnalysisPage { content: AnalysisSummary[]; totalElements: number; totalPages: number; number: number; size: number }
export interface ModerationStatistics {
  totalRecords: number; completed: number; needsReview: number; highPriority: number; failed: number; unavailable: number
  view: 'current' | 'history'; asOf: string
}
export interface ModerationQuery {
  page: number; size: number; q: string; targetType: '' | 'POST' | 'COMMENT'; analysisStatus: '' | AnalysisStatus
  priorityLevel: '' | Priority; recommendedAction?: '' | 'ALLOW' | 'WARNING' | 'REVIEW'
  category: string; view: 'current' | 'history'; order: 'PRIORITY_DESC' | 'EVALUATED_AT_DESC'
  model?: string; from?: string; to?: string
}
export const initialModerationQuery = (): ModerationQuery => ({ page: 0, size: 10, q: '', targetType: '', analysisStatus: '', priorityLevel: '', recommendedAction: '', category: '', view: 'current', order: 'PRIORITY_DESC', model: '', from: '', to: '' })
export type JobStatus = AnalysisSummary['jobStatus']
export interface ModerationJob {
  id: number; targetType: 'POST' | 'COMMENT'; targetId: number; jobStatus: JobStatus; attemptCount: number; configuredModel: string
  createdAt: string; updatedAt: string; nextAttemptAt: string | null; lockedUntil: string | null
  latestAnalysisId: number | null; latestAnalysisAttempt: number | null; errorCode: string | null
}
export interface JobQuery { page: number; size: number; targetType: string; jobStatus: string; model: string }
export interface JobPage {
  content: ModerationJob[]; totalElements: number; totalPages: number; number: number; size: number
  counts: { queued: number; processing: number; failed: number; completed: number; superseded: number }; asOf: string
}
export const initialJobQuery = (): JobQuery => ({ page: 0, size: 5, targetType: '', jobStatus: '', model: '' })
export interface TestLabRequest { clientRequestId: string; text: string; synthetic: true }
export interface TestLabResponse {
  clientRequestId: string
  provider: { analysisStatus: AnalysisStatus; providerFlagged: boolean | null; categoryFlags: Record<string, boolean | null>; categoryScores: Record<string, number>; categoryAppliedInputTypes: Record<string, string[]>; model: string | null; providerRequestId: string | null; errorCode: string | null; attempts: number }
  decision: { recommendedAction: 'ALLOW' | 'WARNING' | 'REVIEW' | null; priorityLevel: Priority | null; riskPriorityScore: number | null; ruleVersion: string; reasonCodes: string[] }
  evaluatedAt: string; configuredModel: string; redactionVersion: string; sandbox: true; persisted: false
}
export interface ModerationLabRepository { testLab(request: TestLabRequest): Promise<TestLabResponse> }
export type RetryReason = 'RETRY_FAILURE' | 'REVIEW_AGAIN'
export interface ModerationAudit {
  id: number; requestedById: number; clientRequestId: string; jobId: number; sourceAnalysisId: number | null
  sourceFingerprint: string; actionType: 'REANALYZE'; reasonCode: RetryReason; attemptBaseline: number; requestedAt: string
}
export interface RetryRequest { clientRequestId: string; expectedAttemptCount: number; reasonCode: RetryReason }
export interface RetryReceipt { audit: ModerationAudit; jobStatus: JobStatus; alreadyRequested: boolean }
export interface AuditPage { content: ModerationAudit[]; totalElements: number; totalPages: number; number: number; size: number }
export interface ModerationRetryRepository {
  retry(jobId: number, request: RetryRequest): Promise<RetryReceipt>
  audit(jobId: number, page: number, size: number): Promise<AuditPage>
}
export interface ModerationRepository {
  status(): Promise<ModerationStatus>
  list(query: ModerationQuery): Promise<AnalysisPage>
  statistics(query: ModerationQuery): Promise<ModerationStatistics>
  detail(id: number): Promise<AnalysisDetail>
  queue?(query: JobQuery): Promise<JobPage>
}
