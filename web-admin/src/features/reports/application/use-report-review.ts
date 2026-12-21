import { defineStore } from 'pinia'
import { AppError } from '@/core/errors/app-error'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { ReportsApiRepository } from '../data/reports-api-repository'
import { useReports } from './use-reports'
import { createReportReviewState } from './report-review-state'
export const useReportReview = defineStore('admin-report-review', () => {
  const reports = useReports()
  return createReportReviewState(new ReportsApiRepository(), adminContentSession(), {
    busy: () => reports.loading || reports.statsLoading,
    refresh: async () => {
      await Promise.all([reports.load(reports.query, true), reports.loadStatistics(true)])
      if (reports.needsLogin) throw new AppError(reports.error ?? 'Phiên đăng nhập không còn quyền quản trị.', 'FORBIDDEN')
    },
    deny: message => { reports.clear(); reports.needsLogin = true; reports.error = message }
  })
})
