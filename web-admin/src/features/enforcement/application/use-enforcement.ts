import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { EnforcementApiRepository } from '../data/enforcement-api-repository'
import { createWorkflowState } from './workflow-state'
export const useEnforcement = defineStore('enforcement', () => createWorkflowState(new EnforcementApiRepository(), adminContentSession()))
export const useAppeals = defineStore('appeals', () => createWorkflowState(new EnforcementApiRepository(), adminContentSession()))
