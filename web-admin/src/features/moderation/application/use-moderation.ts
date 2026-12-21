import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { ModerationApiRepository } from '../data/moderation-api-repository'
import { createModerationState } from './moderation-state'
export const useModeration = defineStore('admin-moderation', () => createModerationState(new ModerationApiRepository(), adminContentSession()))
