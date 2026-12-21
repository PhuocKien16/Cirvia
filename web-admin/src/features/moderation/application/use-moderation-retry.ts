import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { ModerationApiRepository } from '../data/moderation-api-repository'
import { createModerationRetryState } from './moderation-retry-state'
import { useModeration } from './use-moderation'
export const useModerationRetry = defineStore('admin-moderation-retry', () => createModerationRetryState(new ModerationApiRepository(), adminContentSession(), useModeration().deny))
