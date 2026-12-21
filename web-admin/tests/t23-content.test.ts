import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { postImages } from '../src/features/posts/domain/post'
import { safeMediaUrl } from '../src/shared/utils/content-format'

vi.mock('../src/core/config/env', () => ({ env: { apiBaseUrl: 'https://api.cirvia.test/api/v1' } }))

describe('T23 safe media and existing D6A compatibility', () => {
  beforeEach(() => vi.stubGlobal('window', { location: { origin: 'https://admin.cirvia.test' } }))
  afterEach(() => vi.unstubAllGlobals())

  it('resolves upload paths against the configured API origin', () => {
    expect(safeMediaUrl('/uploads/existing.png')).toBe('https://api.cirvia.test/uploads/existing.png')
    expect(safeMediaUrl('https://images.cirvia.test/photo.png')).toBe('https://images.cirvia.test/photo.png')
  })
  it('rejects executable, local-file, inline and credential-bearing URLs without requesting them', () => {
    for (const url of ['javascript:alert(1)', 'data:image/svg+xml,<svg/>', 'file:///C:/private.png', 'https://name:secret@images.test/a.png', '', '  ']) {
      expect(safeMediaUrl(url)).toBeUndefined()
    }
  })
  it('keeps the old single image when no multiple-media representation is present', () => {
    expect(postImages({ imageUrl: '/uploads/legacy.png', media: [] })).toEqual(['/uploads/legacy.png'])
    expect(postImages({ imageUrl: null, media: [] })).toEqual([])
  })
  it('preserves D6A order without duplicating the legacy first image or mutating media', () => {
    const media = [
      { id: 2, type: 'IMAGE' as const, url: '/uploads/second.png', sortOrder: 1 },
      { id: 1, type: 'IMAGE' as const, url: '/uploads/first.png', sortOrder: 0 }
    ]
    expect(postImages({ imageUrl: '/uploads/first.png', media })).toEqual(['/uploads/first.png', '/uploads/second.png'])
    expect(media[0].id).toBe(2)
  })
})
