import { httpClient } from '@/core/http/client'
import { AppError } from '@/core/errors/app-error'
import { env } from '@/core/config/env'
import {
  apiOnly,
  invalid,
  nonNegative,
  optionalText,
  parseContentPage,
  positive,
  record,
  requireContentSuccess
} from '@/shared/data/content-api'
import {
  reportReasons,
  reportStates,
  type ReportDetail,
  type ReportRecord,
  type ReportReviewRepository,
  type ReportReviewRequest,
  type ReportsQuery,
  type ReportsRepository,
  type ReportState,
  type ReportsStatistics
} from '../domain/report'

const optionalId = (value: unknown) =>
  value == null ? null : positive(value) ? value : invalid()

export function parseReport(value: unknown): ReportRecord {
  if (
    !record(value) ||
    !positive(value.id) ||
    !positive(value.reporterId) ||
    typeof value.reporterDisplayName !== 'string' ||
    !['POST', 'COMMENT'].includes(String(value.targetType)) ||
    !reportStates.some((option) => option.value !== null && option.value === value.state) ||
    !reportReasons.some((option) => option.value === value.reason)
  ) {
    return invalid()
  }
  return {
    id: value.id,
    reporterId: value.reporterId,
    reporterDisplayName: value.reporterDisplayName,
    targetType: value.targetType as ReportRecord['targetType'],
    targetId: optionalId(value.targetId),
    targetSnippet: optionalText(value.targetSnippet),
    targetAuthorId: optionalId(value.targetAuthorId),
    targetAuthorDisplayName: optionalText(value.targetAuthorDisplayName),
    reason: value.reason as ReportRecord['reason'],
    detail: optionalText(value.detail),
    state: value.state as ReportState,
    reviewedById: optionalId(value.reviewedById),
    reviewedAt: optionalText(value.reviewedAt),
    resolutionNote: optionalText(value.resolutionNote),
    createdAt: optionalText(value.createdAt)
  }
}

export function parseReportDetail(value: unknown, id: number): ReportDetail {
  if (
    !record(value) ||
    (value.targetVisibility != null &&
      !['PUBLISHED', 'HIDDEN', 'DELETED'].includes(String(value.targetVisibility)))
  ) {
    return invalid()
  }
  const report = parseReport(value.report)
  const targetPostId = optionalId(value.targetPostId)
  if (
    report.id !== id ||
    (report.targetType === 'POST' && report.targetId !== null && targetPostId !== report.targetId)
  ) {
    return invalid()
  }
  return {
    report,
    targetPostId,
    targetVisibility: (value.targetVisibility as ReportDetail['targetVisibility']) ?? null,
    targetText: optionalText(value.targetText)
  }
}

export function parseReportsStatistics(value: unknown): ReportsStatistics {
  if (
    !record(value) ||
    !nonNegative(value.total) ||
    !nonNegative(value.PENDING) ||
    !nonNegative(value.REVIEWED) ||
    !nonNegative(value.RESOLVED) ||
    !nonNegative(value.DISMISSED)
  ) {
    return invalid()
  }
  let byTargetType: ReportsStatistics['byTargetType'] | undefined
  if (value.byTargetType !== undefined && value.byTargetType !== null) {
    if (
      !record(value.byTargetType) ||
      !nonNegative(value.byTargetType.POST) ||
      !nonNegative(value.byTargetType.COMMENT)
    ) {
      return invalid()
    }
    byTargetType = {
      POST: value.byTargetType.POST,
      COMMENT: value.byTargetType.COMMENT
    }
  }
  return {
    total: value.total,
    PENDING: value.PENDING,
    REVIEWED: value.REVIEWED,
    RESOLVED: value.RESOLVED,
    DISMISSED: value.DISMISSED,
    ...(byTargetType ? { byTargetType } : {})
  }
}

export class ReportsApiRepository implements ReportsRepository, ReportReviewRepository {
  async list(query: ReportsQuery) {
    apiOnly()
    const params: Record<string, unknown> = {
      page: query.page,
      size: query.size,
      state: query.state || undefined
    }
    if (query.targetType) params.targetType = query.targetType
    if (query.reason) params.reason = query.reason
    if (query.q && query.q.trim()) params.q = query.q.trim()

    const response = await httpClient.get<unknown>('/admin/reports', {
      params,
      validateStatus: () => true
    })
    requireContentSuccess(response)
    return parseContentPage(response.data, parseReport, query)
  }

  async statistics(): Promise<ReportsStatistics> {
    apiOnly()
    const response = await httpClient.get<unknown>('/admin/reports/statistics', {
      validateStatus: () => true
    })
    if (response.status === 404) {
      const states = [null, 'PENDING', 'REVIEWED', 'RESOLVED', 'DISMISSED'] as const
      const pages = await Promise.all(
        states.map((state) => this.list({ page: 0, size: 1, state }))
      )
      return {
        total: pages[0].totalElements,
        PENDING: pages[1].totalElements,
        REVIEWED: pages[2].totalElements,
        RESOLVED: pages[3].totalElements,
        DISMISSED: pages[4].totalElements
      }
    }
    requireContentSuccess(response)
    return parseReportsStatistics(response.data)
  }

  async detail(id: number): Promise<ReportDetail> {
    apiOnly()
    const response = await httpClient.get<unknown>(`/admin/reports/${id}`, {
      validateStatus: () => true
    })
    if (response.status === 404) {
      throw new AppError(
        'Báo cáo không tồn tại hoặc máy chủ chưa cập nhật chức năng chi tiết. Hãy làm mới sau khi backend cập nhật.',
        'NOT_FOUND',
        undefined,
        404
      )
    }
    requireContentSuccess(response)
    return parseReportDetail(response.data, id)
  }

  async supportsReview() {
    apiOnly()
    const api = new URL(env.apiBaseUrl, window.location.origin)
    const response = await httpClient.get<unknown>(new URL('/v3/api-docs', api).href, {
      validateStatus: () => true
    })
    const path =
      response.status === 200 && record(response.data) && record(response.data.paths)
        ? response.data.paths['/api/v1/admin/reports/{id}/review']
        : null
    return record(path) && record(path.patch)
  }

  async review(id: number, request: ReportReviewRequest): Promise<ReportDetail> {
    apiOnly()
    const response = await httpClient.patch<unknown>(`/admin/reports/${id}/review`, request, {
      validateStatus: () => true
    })
    if (response.status === 409) {
      throw new AppError(
        record(response.data) && typeof response.data.message === 'string'
          ? response.data.message
          : 'Báo cáo đã thay đổi hoặc xung đột với dữ liệu hiện có.',
        'REPORT_CONFLICT',
        undefined,
        409
      )
    }
    requireContentSuccess(response)
    const result = parseReportDetail(response.data, id)
    if (
      result.report.state !== request.state ||
      result.report.reviewedById === null ||
      !result.report.reviewedAt ||
      !Number.isFinite(Date.parse(result.report.reviewedAt))
    ) {
      return invalid()
    }
    return result
  }
}
