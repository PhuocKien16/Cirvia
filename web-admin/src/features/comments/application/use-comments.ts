import { defineStore } from 'pinia'
import { createContentListState } from '@/shared/application/content-list-state'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { CommentsApiRepository } from '../data/comments-api-repository'
export const useComments = defineStore('admin-comments', () => createContentListState(new CommentsApiRepository(), adminContentSession()))
