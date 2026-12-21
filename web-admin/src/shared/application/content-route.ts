import { computed } from 'vue'
import { useRoute, useRouter, type LocationQuery } from 'vue-router'
import type { ContentQuery } from '@/shared/domain/content-page'
export function readContentQuery(query: LocationQuery, comments = false): ContentQuery {
  const integer = (value: unknown) => typeof value === 'string' && /^\d+$/.test(value) && Number.isSafeInteger(Number(value)) ? Number(value) : undefined
  const page = integer(query.page), size = integer(query.size), postId = integer(query.postId)
  return { page: page != null && page <= 1_000_000 ? page : 0, size: [5, 10, 20, 50].includes(size ?? 0) ? size! : 10,
    q: typeof query.q === 'string' ? query.q.trim().slice(0, 120) : '',
    visibility: ['PUBLISHED', 'HIDDEN', 'DELETED'].includes(String(query.visibility)) ? query.visibility as ContentQuery['visibility'] : null,
    ...(comments && postId && postId > 0 ? { postId } : {}) }
}
export function useContentRoute(comments = false) {
  const route = useRoute(), router = useRouter()
  const query = computed(() => readContentQuery(route.query, comments))
  function update(value: ContentQuery) {
    return router.push({ query: { page: value.page || undefined, size: value.size !== 10 ? value.size : undefined,
      q: value.q || undefined, visibility: value.visibility || undefined, postId: comments ? value.postId : undefined } })
  }
  return { query, update }
}
