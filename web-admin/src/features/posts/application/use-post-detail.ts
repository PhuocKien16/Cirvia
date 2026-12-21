import { defineStore } from 'pinia'
import { adminContentSession } from '@/shared/application/admin-content-session'
import { PostsApiRepository } from '../data/posts-api-repository'
import { createPostDetailState } from './post-detail-state'
export const usePostDetail = defineStore('admin-post-detail', () => createPostDetailState(new PostsApiRepository(), adminContentSession()))
