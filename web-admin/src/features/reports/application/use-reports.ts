import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { ReportsApiRepository } from '../data/reports-api-repository'
import { createReportsState } from './reports-state'
export const useReports = defineStore('admin-reports', () => createReportsState(new ReportsApiRepository(), adminContentSession()))
