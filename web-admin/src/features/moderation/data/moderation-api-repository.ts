import { AppError } from '@/core/errors/app-error'
import { httpClient } from '@/core/http/client'
import { apiOnly, invalid, positive, record, parseContentPage } from '@/shared/data/content-api'
import type { AnalysisDetail, AnalysisSummary, ModerationQuery, ModerationRepository, ModerationLabRepository, TestLabRequest, TestLabResponse, ModerationStatistics, ModerationStatus, JobPage, JobQuery, ModerationJob } from '../domain/moderation'
import { sourceStates } from '../domain/moderation'
import type { ModerationRetryRepository, ModerationAudit, RetryRequest, RetryReceipt } from '../domain/moderation'

const statuses = ['COMPLETED', 'FAILED', 'UNAVAILABLE']
const text = (v: unknown): v is string => typeof v === 'string'
const nullableText = (v: unknown) => v === null || text(v)
const count = (v: unknown) => Number.isSafeInteger(v) && Number(v) >= 0
const within = (v: unknown, max: number) => v === null || typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= max
const strings = (v: unknown): v is string[] => Array.isArray(v) && v.every(text)
const date = (v: unknown) => text(v) && Number.isFinite(Date.parse(v))

export function parseModerationStatus(v: unknown): ModerationStatus {
  if (!record(v) || typeof v.enabled !== 'boolean' || typeof v.keyConfigured !== 'boolean' || !text(v.model) ||
    !['READY', 'SCHEMA_MISSING', 'DATABASE_UNAVAILABLE'].includes(String(v.storageState)) || v.observeOnly !== true ||
    typeof v.rankingEnabled !== 'boolean' || !text(v.ruleVersion) || !count(v.pendingInProcess) ||
    v.persistencePending !== undefined && !count(v.persistencePending) || v.retrySupported !== undefined && typeof v.retrySupported !== 'boolean') return invalid()
  return v as unknown as ModerationStatus
}
export function parseAnalysis(v: unknown): AnalysisSummary {
  if (!record(v) || !positive(v.id) || !positive(v.jobId) || !positive(v.targetId) || !['POST', 'COMMENT'].includes(String(v.targetType)) ||
    !(v.postId === null || positive(v.postId)) || !(v.authorId === null || positive(v.authorId)) || !nullableText(v.authorName) || !nullableText(v.excerpt) ||
    !(v.publicationStatus === null || ['PUBLISHED', 'HIDDEN', 'DELETED'].includes(String(v.publicationStatus))) ||
    typeof v.contentAvailable !== 'boolean' || typeof v.sourceCurrent !== 'boolean' || !sourceStates.includes(v.sourceState as typeof sourceStates[number]) || !statuses.includes(String(v.analysisStatus)) ||
    !(v.providerFlagged === null || typeof v.providerFlagged === 'boolean') ||
    !(v.recommendedAction === null || ['ALLOW', 'WARNING', 'REVIEW'].includes(String(v.recommendedAction))) ||
    !(v.priorityLevel === null || ['LOW', 'MEDIUM', 'HIGH'].includes(String(v.priorityLevel))) ||
    !within(v.riskPriorityScore, 100) || !within(v.highestCategoryScore, 1) || !strings(v.detectedCategories) ||
    !nullableText(v.model) || !text(v.ruleVersion) || !date(v.evaluatedAt) || !(v.validUntil === null || date(v.validUntil)) || !nullableText(v.errorCode) ||
    !['QUEUED', 'PROCESSING', 'COMPLETED', 'FAILED', 'SUPERSEDED'].includes(String(v.jobStatus))) return invalid()
  if (v.analysisStatus !== 'COMPLETED' && [v.providerFlagged, v.recommendedAction, v.priorityLevel, v.riskPriorityScore, v.highestCategoryScore].some(x => x !== null)) return invalid()
  if (v.analysisStatus === 'COMPLETED' && (v.providerFlagged === null || v.recommendedAction === null || v.priorityLevel === null || v.errorCode !== null)) return invalid()
  if ((!v.contentAvailable || !v.sourceCurrent) && v.excerpt !== null) return invalid()
  if ((v.sourceState === 'CURRENT') !== v.sourceCurrent ||
    (['CURRENT', 'EDITED', 'ANALYSIS_SUPERSEDED'].includes(String(v.sourceState))) !== v.contentAvailable ||
    v.sourceState === 'PARENT_DELETED' && v.targetType !== 'COMMENT') return invalid()
  if (v.analysisAttempt !== undefined && !positive(v.analysisAttempt)) return invalid()
  return v as unknown as AnalysisSummary
}
export function parseAnalysisDetail(v: unknown): AnalysisDetail {
  if (!record(v)) return invalid()
  const analysis = parseAnalysis(v.analysis)
  if (!nullableText(v.contentText) || !text(v.contentFingerprint) || !/^[a-f0-9]{64}$/.test(v.contentFingerprint) ||
    !text(v.configuredModel) || !text(v.redactionVersion) || !nullableText(v.providerRequestId) || !count(v.providerAttempts) || Number(v.providerAttempts) > 2 ||
    !record(v.categoryFlags) || !Object.values(v.categoryFlags).every(x => x === null || typeof x === 'boolean') ||
    !record(v.categoryScores) || !Object.values(v.categoryScores).every(x => typeof x === 'number' && within(x, 1)) ||
    !record(v.categoryAppliedInputTypes) || !Object.values(v.categoryAppliedInputTypes).every(strings) || !strings(v.reasonCodes)) return invalid()
  if ((!analysis.contentAvailable || !analysis.sourceCurrent) && v.contentText !== null) return invalid()
  return { ...v, analysis } as unknown as AnalysisDetail
}
export function parseModerationStatistics(v: unknown): ModerationStatistics {
  if (!record(v) || !['totalRecords', 'completed', 'needsReview', 'highPriority', 'failed', 'unavailable'].every(key => count(v[key])) ||
    !['current', 'history'].includes(String(v.view)) || !date(v.asOf) ||
    Number(v.completed) + Number(v.failed) + Number(v.unavailable) !== v.totalRecords ||
    Number(v.needsReview) > Number(v.completed) || Number(v.highPriority) > Number(v.completed)) return invalid()
  return v as unknown as ModerationStatistics
}
export function requireModerationSuccess(response: { status: number; data: unknown }, detail = false) {
  if (response.status === 401) throw new AppError('Phiên đăng nhập đã hết hạn hoặc chưa hợp lệ. Vui lòng đăng nhập lại.', 'UNAUTHORIZED')
  if (response.status === 403) throw new AppError('Quyền truy cập bị hạn chế. Vui lòng đăng nhập bằng tài khoản ADMIN còn quyền quản trị.', 'FORBIDDEN')
  if (response.status === 404) throw new AppError(detail ? 'Không tìm thấy bản phân tích này.' : 'Backend đang chạy chưa cung cấp API lịch sử AI. Cần khởi động bản Backend có FIX-T25B.', detail ? 'NOT_FOUND' : 'API_MISSING')
  if (response.status < 200 || response.status >= 300) {
    const code = record(response.data) && ['SCHEMA_MISSING', 'DATABASE_UNAVAILABLE'].includes(String(response.data.code)) ? String(response.data.code) : 'MODERATION_REQUEST_FAILED'
    throw new AppError(code === 'SCHEMA_MISSING' ? 'Database chưa có schema lịch sử AI đã được duyệt.' : code === 'DATABASE_UNAVAILABLE' ? 'Chưa kết nối được kho lịch sử AI.' : 'API lịch sử AI trả lỗi. Hãy thử tải lại.', code)
  }
}
export function parseJobPage(v: unknown, query: JobQuery): JobPage {
  if (!record(v) || !record(v.counts) || !['queued', 'processing', 'failed', 'completed', 'superseded'].every(k => count((v.counts as Record<string, unknown>)[k])) || !date(v.asOf)) return invalid()
  const parsed = parseContentPage(v, (row: unknown): ModerationJob => {
    if (!record(row) || !positive(row.id) || !positive(row.targetId) || !['POST', 'COMMENT'].includes(String(row.targetType)) ||
      !['QUEUED', 'PROCESSING', 'COMPLETED', 'FAILED', 'SUPERSEDED'].includes(String(row.jobStatus)) || !count(row.attemptCount) || !text(row.configuredModel) ||
      !date(row.createdAt) || !date(row.updatedAt) || !(row.nextAttemptAt === null || date(row.nextAttemptAt)) || !(row.lockedUntil === null || date(row.lockedUntil)) ||
      !(row.latestAnalysisId === null || positive(row.latestAnalysisId)) || !(row.latestAnalysisAttempt === null || positive(row.latestAnalysisAttempt)) || !nullableText(row.errorCode)) return invalid()
    return row as unknown as ModerationJob
  }, query)
  return { ...parsed, counts: v.counts as unknown as JobPage['counts'], asOf: String(v.asOf) }
}
export function moderationParams(query: ModerationQuery) {
  const result = { ...query }
  for (const key of ['from', 'to'] as const) if (result[key]) {
    const value = new Date(result[key]!); if (!Number.isFinite(value.getTime())) throw new AppError('Thời gian lọc không hợp lệ.', 'INVALID_FILTER')
    result[key] = value.toISOString()
  }
  if (result.from && result.to && result.from >= result.to) throw new AppError('Thời gian kết thúc phải sau thời gian bắt đầu.', 'INVALID_FILTER')
  return result
}
export function parseTestLab(v: unknown): TestLabResponse {
  if (!record(v) || !text(v.clientRequestId) || !/^[a-f0-9-]{36}$/i.test(v.clientRequestId) || !record(v.provider) || !record(v.decision) ||
    v.sandbox !== true || v.persisted !== false || !date(v.evaluatedAt) || !text(v.configuredModel) || !text(v.redactionVersion)) return invalid()
  const p = v.provider, d = v.decision
  if (!statuses.includes(String(p.analysisStatus)) || !(p.providerFlagged === null || typeof p.providerFlagged === 'boolean') ||
    !nullableText(p.model) || !nullableText(p.providerRequestId) || !nullableText(p.errorCode) || !count(p.attempts) || Number(p.attempts) > 2 ||
    !record(p.categoryFlags) || !Object.values(p.categoryFlags).every(x => x === null || typeof x === 'boolean') ||
    !record(p.categoryScores) || !Object.values(p.categoryScores).every(x => typeof x === 'number' && within(x, 1)) ||
    !record(p.categoryAppliedInputTypes) || !Object.values(p.categoryAppliedInputTypes).every(strings) ||
    !(d.recommendedAction === null || ['ALLOW', 'REVIEW', 'WARNING'].includes(String(d.recommendedAction))) ||
    !(d.priorityLevel === null || ['LOW', 'MEDIUM', 'HIGH'].includes(String(d.priorityLevel))) || !within(d.riskPriorityScore, 100) || !text(d.ruleVersion) || !strings(d.reasonCodes)) return invalid()
  if (p.analysisStatus === 'COMPLETED') {
    const keys = Object.keys(p.categoryFlags).sort().join('|')
    if (p.providerFlagged === null || !p.model || !p.providerRequestId || p.errorCode !== null || !keys || keys !== Object.keys(p.categoryScores).sort().join('|') || keys !== Object.keys(p.categoryAppliedInputTypes).sort().join('|') || d.recommendedAction === null || d.priorityLevel === null) return invalid()
  } else if ([p.providerFlagged, p.model, p.providerRequestId, d.recommendedAction, d.priorityLevel, d.riskPriorityScore].some(x => x !== null) || !p.errorCode || Object.keys(p.categoryFlags).length || Object.keys(p.categoryScores).length || Object.keys(p.categoryAppliedInputTypes).length) return invalid()
  return v as unknown as TestLabResponse
}
export function parseModerationAudit(v: unknown): ModerationAudit {
  if (!record(v) || !positive(v.id) || !positive(v.requestedById) || !positive(v.jobId) || !text(v.clientRequestId) || !/^[a-f0-9-]{36}$/i.test(v.clientRequestId) ||
    !(v.sourceAnalysisId === null || positive(v.sourceAnalysisId)) || !text(v.sourceFingerprint) || !/^[a-f0-9]{64}$/.test(v.sourceFingerprint) || v.actionType !== 'REANALYZE' ||
    !['RETRY_FAILURE', 'REVIEW_AGAIN'].includes(String(v.reasonCode)) || !count(v.attemptBaseline) || !date(v.requestedAt)) return invalid()
  return v as unknown as ModerationAudit
}
export class ModerationApiRepository implements ModerationRepository, ModerationLabRepository, ModerationRetryRepository {
  private async get(path: string, params?: object, detail = false): Promise<unknown> {
    apiOnly()
    const result = await httpClient.get<unknown>(`/admin/moderation/${path}`, { params, validateStatus: () => true })
    requireModerationSuccess(result, detail)
    return result.data
  }
  async status() { return parseModerationStatus(await this.get('status')) }
  async list(query: ModerationQuery) { return parseContentPage(await this.get('analyses', moderationParams(query)), parseAnalysis, query) }
  async statistics(query: ModerationQuery) { return parseModerationStatistics(await this.get('statistics', moderationParams(query))) }
  async detail(id: number) { if (!positive(id)) return invalid(); return parseAnalysisDetail(await this.get(`analyses/${id}`, undefined, true)) }
  async queue(query: JobQuery) { return parseJobPage(await this.get('jobs', query), query) }
  async testLab(request: TestLabRequest) {
    apiOnly()
    const result = await httpClient.post<unknown>('/admin/moderation/test-lab', request, { validateStatus: () => true })
    if (result.status === 409) throw new AppError('Yêu cầu đang chạy hoặc mã UUID đã được dùng cho văn bản khác. Thử tải kết quả lại sau.', 'TEST_LAB_CONFLICT')
    if (result.status === 429) throw new AppError('Test Lab đã đạt giới hạn lượt hoặc đang bận. Vui lòng chờ rồi thử lại.', 'TEST_LAB_RATE_LIMITED')
    if (result.status === 400) throw new AppError('Văn bản hoặc xác nhận dữ liệu thử nghiệm chưa hợp lệ.', 'INVALID_TEST_LAB_REQUEST')
    requireModerationSuccess(result)
    const parsed = parseTestLab(result.data)
    if (parsed.clientRequestId.toLowerCase() !== request.clientRequestId.toLowerCase()) return invalid()
    return parsed
  }
  async audit(jobId: number, page: number, size: number) {
    if (!positive(jobId)) return invalid()
    const parsed = parseContentPage(await this.get(`jobs/${jobId}/requests`, { page, size }), parseModerationAudit, { page, size })
    if (parsed.content.some(row => row.jobId !== jobId)) return invalid()
    return parsed
  }
  async retry(jobId: number, request: RetryRequest): Promise<RetryReceipt> {
    apiOnly(); if (!positive(jobId)) return invalid()
    const result = await httpClient.post<unknown>(`/admin/moderation/jobs/${jobId}/retry`, request, { validateStatus: () => true })
    if (result.status === 400) throw new AppError('Mã yêu cầu, phiên bản hoặc lý do phân tích lại chưa hợp lệ.', 'INVALID_REANALYSIS_REQUEST')
    if (result.status === 404) throw new AppError('Không tìm thấy công việc AI. Tải lại hàng đợi.', 'REANALYSIS_JOB_NOT_FOUND')
    if (result.status === 409) throw new AppError('Công việc, nội dung hoặc yêu cầu đã thay đổi. Tải hàng đợi mới nhất trước khi tạo yêu cầu khác.', 'REANALYSIS_CONFLICT')
    if (result.status === 429) throw new AppError('Đã đạt giới hạn 3 yêu cầu/Admin/giờ hoặc thời gian chờ giữa hai yêu cầu. Vui lòng chờ.', 'REANALYSIS_RATE_LIMITED')
    if (result.status === 503) throw new AppError('Chưa xác nhận được audit/yêu cầu hoặc provider chưa sẵn sàng. Giữ nguyên mã yêu cầu khi thử lại.', 'REANALYSIS_UNAVAILABLE')
    requireModerationSuccess(result)
    if (!record(result.data) || typeof result.data.alreadyRequested !== 'boolean' || !['QUEUED', 'PROCESSING', 'COMPLETED', 'FAILED', 'SUPERSEDED'].includes(String(result.data.jobStatus))) return invalid()
    const audit = parseModerationAudit(result.data.audit)
    if (audit.jobId !== jobId || audit.clientRequestId.toLowerCase() !== request.clientRequestId.toLowerCase() || audit.attemptBaseline !== request.expectedAttemptCount || audit.reasonCode !== request.reasonCode) return invalid()
    return { audit, jobStatus: result.data.jobStatus, alreadyRequested: result.data.alreadyRequested } as RetryReceipt
  }
}
