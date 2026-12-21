import { defineStore } from 'pinia'
import { createContentListState } from '@/shared/application/content-list-state'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { PostsApiRepository } from '../data/posts-api-repository'
export const usePosts = defineStore('admin-posts', () => createContentListState(new PostsApiRepository(), adminContentSession()))
