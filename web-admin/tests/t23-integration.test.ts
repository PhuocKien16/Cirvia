import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { createContentListState } from '../src/shared/application/content-list-state'
import { createPostDetailState } from '../src/features/posts/application/post-detail-state'
import { readContentQuery } from '../src/shared/application/content-route'
import { parseContentPage, supportsContentDelete } from '../src/shared/data/content-api'
import { PostsApiRepository, parsePost } from '../src/features/posts/data/posts-api-repository'
import { CommentsApiRepository, parseComment } from '../src/features/comments/data/comments-api-repository'
import type { ContentPage, ContentRepository, ContentQuery } from '../src/shared/domain/content-page'
import type { PostRecord } from '../src/features/posts/domain/post'

vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn(), delete: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const query: ContentQuery = { page: 0, size: 10, q: '', visibility: null }
const row = (id = 1): PostRecord => ({ id, authorId: 5, authorDisplayName: 'Tác giả thử', authorAvatarId: null, text: '<img src=x onerror=alert(1)>',
  visibility: 'PUBLISHED', createdAt: null, imageUrl: null, media: [], locationName: null, likeCount: 2, commentCount: 3 })
const page = (items = [row()], q = query): ContentPage<PostRecord> => ({ content: items, totalElements: items.length, totalPages: items.length ? 1 : 0, number: q.page, size: q.size })
function deferred<T>() {
  let resolve!: (value: T) => void, reject!: (reason: unknown) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}
const disposers: (() => void)[] = []
function fixture() {
  const repository: ContentRepository<PostRecord> = { list: vi.fn(async () => page()), supportsDeletion: vi.fn(async () => true), remove: vi.fn(async () => {}) }
  const session = ref<string | null>('admin-A'), state = createContentListState(repository, session)
  disposers.push(state.dispose)
  return { repository, session, state }
}
beforeEach(() => { vi.clearAllMocks(); vi.stubGlobal('window', { location: { origin: 'https://admin.test' } }) })
afterEach(() => { disposers.splice(0).forEach(stop => stop()); vi.unstubAllGlobals() })

describe('T23 page and session isolation', () => {
  it('uses server totals and keeps zero-based page/filter parameters', async () => {
    const f = fixture(), next = { ...query, page: 2, size: 5, q: 'nội dung', visibility: 'HIDDEN' as const }
    vi.mocked(f.repository.list).mockResolvedValue({ content: [row(11)], number: 2, size: 5, totalElements: 93, totalPages: 19 })
    await f.state.load(next)
    expect(f.repository.list).toHaveBeenCalledWith(next)
    expect(f.state.total.value).toBe(93)
    expect(f.state.params.value.page).toBe(2)
  })
  it('coalesces the same page, but ignores a late response after a new search', async () => {
    const f = fixture(), old = deferred<ContentPage<PostRecord>>()
    vi.mocked(f.repository.list).mockReturnValueOnce(old.promise).mockResolvedValueOnce(page([row(2)]))
    const first = f.state.load(query)
    expect(f.state.load(query)).toBe(first)
    await f.state.load({ ...query, q: 'new' })
    old.resolve(page([row(1)])); await first
    expect(f.state.items.value[0].id).toBe(2)
    expect(f.repository.list).toHaveBeenCalledTimes(2)
  })
  it('clears private rows on session change and ignores old errors', async () => {
    const f = fixture(), old = deferred<ContentPage<PostRecord>>()
    vi.mocked(f.repository.list).mockReturnValueOnce(old.promise)
    const first = f.state.load()
    f.session.value = 'admin-B'
    await f.state.load()
    old.reject(new AppError('A error', 'FORBIDDEN')); await first
    expect(f.state.error.value).toBeNull()
    expect(f.state.items.value).toEqual([row()])
    f.session.value = null
    expect(f.state.items.value).toEqual([])
    expect(f.state.total.value).toBe(0)
  })
  it('clears rows on denial/network error and supports retry without exposing old totals', async () => {
    const f = fixture(); await f.state.load()
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Denied', 'FORBIDDEN'))
    await f.state.load(query, true)
    expect(f.state.needsLogin.value).toBe(true)
    expect(f.state.items.value).toEqual([])
    expect(f.state.total.value).toBe(0)
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Network Error', 'NETWORK_ERROR'))
    await f.state.load(query, true)
    expect(f.state.error.value).toContain('kết nối')
    await f.state.load(query, true)
    expect(f.state.loaded.value).toBe(true)
  })
})
describe('T23 deletion state', () => {
  it('returns to the last valid page after deleting the final matching item', async () => {
    const f = fixture(), last = { ...query, page: 1, size: 5, visibility: 'PUBLISHED' as const }
    vi.mocked(f.repository.list).mockResolvedValueOnce({ content: [row()], totalElements: 6, totalPages: 2, number: 1, size: 5 })
      .mockResolvedValueOnce({ content: [], totalElements: 5, totalPages: 1, number: 1, size: 5 })
      .mockResolvedValueOnce({ content: [row(2)], totalElements: 5, totalPages: 1, number: 0, size: 5 })
    await f.state.load(last)
    expect(await f.state.remove(f.state.items.value[0])).toBe(true)
    expect(f.state.params.value.page).toBe(0)
    expect(f.state.total.value).toBe(5)
    expect(f.repository.list).toHaveBeenLastCalledWith({ ...last, page: 0 })
  })
  it('prevents duplicate deletion and refresh races, then reloads confirmed server state', async () => {
    const f = fixture(), result = deferred<void>()
    await f.state.load()
    const target = f.state.items.value[0]
    vi.mocked(f.repository.remove).mockReturnValue(result.promise)
    const change = f.state.remove(target)
    expect(await f.state.remove(target)).toBe(false)
    await f.state.load(query, true)
    expect(f.repository.list).toHaveBeenCalledTimes(1)
    expect(f.state.items.value[0].visibility).toBe('PUBLISHED')
    vi.mocked(f.repository.list).mockResolvedValue(page([{ ...row(), visibility: 'DELETED' }]))
    result.resolve(); expect(await change).toBe(true)
    expect(f.repository.remove).toHaveBeenCalledTimes(1)
    expect(f.state.items.value[0].visibility).toBe('DELETED')
  })
  it('does not show success on failure or submit missing/deleted/unavailable targets', async () => {
    const f = fixture(); await f.state.load()
    vi.mocked(f.repository.remove).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    expect(await f.state.remove(f.state.items.value[0])).toBe(false)
    expect(f.state.items.value[0].visibility).toBe('PUBLISHED')
    expect(f.state.mutationError.value).toContain('làm mới')
    expect(await f.state.remove(row(99))).toBe(false)
    vi.mocked(f.repository.supportsDeletion).mockResolvedValue(false)
    await f.state.load(query, true)
    expect(await f.state.remove(f.state.items.value[0])).toBe(false)
    expect(f.repository.remove).toHaveBeenCalledTimes(1)
  })
  it('does not apply old-account deletion and clears all state on permission loss', async () => {
    const f = fixture(), old = deferred<void>(); await f.state.load()
    vi.mocked(f.repository.remove).mockReturnValueOnce(old.promise)
    const change = f.state.remove(f.state.items.value[0]); f.session.value = 'admin-B'; await f.state.load()
    old.resolve(); expect(await change).toBe(false)
    expect(f.state.items.value[0].visibility).toBe('PUBLISHED')
    vi.mocked(f.repository.remove).mockRejectedValue(new AppError('Expired', 'FORBIDDEN'))
    expect(await f.state.remove(f.state.items.value[0])).toBe(false)
    expect(f.state.needsLogin.value).toBe(true)
    expect(f.state.items.value).toEqual([])
  })
})
describe('T23 post detail lifecycle', () => {
  it('ignores late detail after close, change of post or change of account', async () => {
    const first = deferred<PostRecord>(), second = deferred<PostRecord>(), session = ref<string | null>('A')
    const repository = { detail: vi.fn().mockReturnValueOnce(first.promise).mockReturnValueOnce(second.promise).mockResolvedValue(row(3)) }
    const state = createPostDetailState(repository, session); disposers.push(state.dispose)
    const a = state.open(1), b = state.open(2)
    second.resolve(row(2)); await b
    first.reject(new AppError('old error', 'FORBIDDEN')); await a
    expect(state.post.value?.id).toBe(2); expect(state.error.value).toBeNull()
    state.close(); expect(state.post.value).toBeNull()
    await state.open(3); session.value = 'B'
    expect(state.id.value).toBeNull(); expect(state.post.value).toBeNull()
  })
})
describe('T23 exact contracts and safe projection', () => {
  it('projects post/comment fields and rejects missing or inconsistent page metadata', () => {
    expect(parsePost({ ...row(), token: 'never-carry', authorEmail: 'private@example.test' })).toEqual(row())
    const comment = { ...row(), postId: 7, parentCommentId: 4 }
    expect(parseComment(comment)).not.toHaveProperty('likeCount')
    expect(parseComment(comment).parentCommentId).toBe(4)
    expect(() => parseComment({ ...comment, postId: -1 })).toThrow(AppError)
    expect(() => parseContentPage({ ...page(), totalElements: 90 }, parsePost, query)).toThrow(AppError)
    expect(() => parseContentPage({ ...page(), content: [row(), row()], totalElements: 2 }, parsePost, query)).toThrow(AppError)
    expect(() => parsePost({ ...row(), visibility: 'UNKNOWN' })).toThrow(AppError)
  })
  it('uses approved admin read routes and all server filter parameters', async () => {
    const posts = new PostsApiRepository(), comments = new CommentsApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: page() })
    expect((await posts.list(query)).totalElements).toBe(1)
    expect(httpClient.get).toHaveBeenCalledWith('/admin/posts', expect.objectContaining({ params: expect.objectContaining({ page: 0, size: 10 }) }))
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: page([{ ...row(), postId: 7, parentCommentId: null } as PostRecord]) })
    await comments.list({ ...query, postId: 7, q: 'text' })
    expect(httpClient.get).toHaveBeenLastCalledWith('/admin/comments', expect.objectContaining({ params: expect.objectContaining({ postId: 7, q: 'text' }) }))
  })
  it('requires the exact detail ID and 204 deletion, and preserves empty-body 403', async () => {
    const posts = new PostsApiRepository(), comments = new CommentsApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: row(2) })
    await expect(posts.detail(1)).rejects.toMatchObject({ code: 'INVALID_RESPONSE' })
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 403, data: '' })
    await expect(posts.list(query)).rejects.toMatchObject({ code: 'FORBIDDEN' })
    vi.mocked(httpClient.delete).mockResolvedValueOnce({ status: 204, data: '' })
    await comments.remove(parseComment({ ...row(), postId: 7, parentCommentId: null }))
    expect(httpClient.delete).toHaveBeenCalledWith('/admin/posts/7/comments/1', expect.any(Object))
    vi.mocked(httpClient.delete).mockResolvedValueOnce({ status: 200, data: {} })
    await expect(posts.remove(row())).rejects.toMatchObject({ code: 'INVALID_RESPONSE' })
  })
  it('only advertises deletion when the running server OpenAPI declares DELETE', async () => {
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: {} } })
    expect(await supportsContentDelete('/api/v1/admin/posts/{id}')).toBe(false)
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: { '/api/v1/admin/posts/{id}': { delete: {} } } } })
    expect(await supportsContentDelete('/api/v1/admin/posts/{id}')).toBe(true)
  })
  it('restores page/filter query and safely normalizes malformed route parameters', () => {
    expect(readContentQuery({ page: '2', size: '5', postId: '7', q: ' abc ', visibility: 'HIDDEN' }, true)).toEqual({ page: 2, size: 5, postId: 7, q: 'abc', visibility: 'HIDDEN' })
    expect(readContentQuery({ page: '-1', size: '999', postId: 'javascript:x', visibility: 'ADMIN' }, true)).toEqual(query)
  })
})
