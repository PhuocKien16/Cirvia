import type { ContentPage } from '@/shared/domain/content-page'

export type ReportState = 'PENDING' | 'REVIEWED' | 'RESOLVED' | 'DISMISSED'
export type ReportTarget = 'POST' | 'COMMENT'
export type ReportReason =
  | 'INAPPROPRIATE'
  | 'SPAM'
  | 'HARASSMENT'
  | 'FALSE_INFORMATION'
  | 'DANGEROUS'
  | 'OTHER'

export interface ReportRecord {
  id: number
  reporterId: number
  reporterDisplayName: string
  targetType: ReportTarget
  targetId: number | null
  targetSnippet: string | null
  targetAuthorId: number | null
  targetAuthorDisplayName: string | null
  reason: ReportReason
  detail: string | null
  state: ReportState
  reviewedById: number | null
  reviewedAt: string | null
  resolutionNote: string | null
  createdAt: string | null
}

export interface ReportsQuery {
  page: number
  size: number
  state: ReportState | null
  targetType?: ReportTarget | null
  reason?: ReportReason | null
  q?: string
}

export type ReportsStatistics = {
  total: number
  byTargetType?: {
    POST: number
    COMMENT: number
  }
} & Record<ReportState, number>

export interface ReportsRepository {
  list(query: ReportsQuery): Promise<ContentPage<ReportRecord>>
  statistics(): Promise<ReportsStatistics>
}

export interface ReportDetail {
  report: ReportRecord
  targetPostId: number | null
  targetVisibility: 'PUBLISHED' | 'HIDDEN' | 'DELETED' | null
  targetText: string | null
}

export interface ReportReviewRequest {
  expectedState: ReportState
  state: ReportState
  resolutionNote?: string
}

export interface ReportReviewRepository {
  detail(id: number): Promise<ReportDetail>
  review(id: number, request: ReportReviewRequest): Promise<ReportDetail>
  supportsReview(): Promise<boolean>
}

export function reportTransitions(state: ReportState): ReportState[] {
  if (state === 'PENDING') return ['REVIEWED', 'DISMISSED']
  if (state === 'REVIEWED') return ['RESOLVED', 'DISMISSED']
  return []
}

export const reviewActionLabel = (state: ReportState) =>
  state === 'REVIEWED'
    ? 'Đánh dấu đã xem xét'
    : state === 'RESOLVED'
      ? 'Ghi nhận đã giải quyết'
      : 'Bác bỏ báo cáo'

export const reportStates: { label: string; value: ReportState | null }[] = [
  { label: 'Tất cả trạng thái', value: null },
  { label: 'Chờ xử lý', value: 'PENDING' },
  { label: 'Đã xem xét', value: 'REVIEWED' },
  { label: 'Đã giải quyết', value: 'RESOLVED' },
  { label: 'Đã bác bỏ', value: 'DISMISSED' }
]

export const reportReasons: { label: string; value: ReportReason }[] = [
  { label: 'Nội dung không phù hợp', value: 'INAPPROPRIATE' },
  { label: 'Spam hoặc quảng cáo', value: 'SPAM' },
  { label: 'Quấy rối hoặc xúc phạm', value: 'HARASSMENT' },
  { label: 'Thông tin sai lệch', value: 'FALSE_INFORMATION' },
  { label: 'Nội dung nguy hiểm', value: 'DANGEROUS' },
  { label: 'Lý do khác', value: 'OTHER' }
]

export const reportStateLabel = (state: ReportState) =>
  reportStates.find((option) => option.value === state)!.label

export const reportReasonLabel = (reason: ReportReason) =>
  reportReasons.find((option) => option.value === reason)!.label

export function filterLoadedReports(
  rows: ReportRecord[],
  type: ReportTarget | null,
  reason: ReportReason | null
) {
  return rows.filter(
    (row) => (!type || row.targetType === type) && (!reason || row.reason === reason)
  )
}
