import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { ModerationApiRepository } from '../data/moderation-api-repository'
import { createModerationLabState } from './moderation-lab-state'
import { useModeration } from './use-moderation'
export const useModerationLab = defineStore('admin-moderation-lab', () => createModerationLabState(new ModerationApiRepository(), adminContentSession(), useModeration().deny))
