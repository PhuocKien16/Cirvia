export type DataMode = 'api' | 'mock'

export interface ResolvedAdminEnv {
  apiBaseUrl: string
  dataMode: DataMode
  isProduction: boolean
}

export function resolveAdminEnv(
  rawEnv: {
    VITE_API_BASE_URL?: string
    VITE_DATA_MODE?: string
    PROD?: boolean
  } = import.meta.env
): ResolvedAdminEnv {
  const isProduction = Boolean(rawEnv.PROD)
  const rawMode = (rawEnv.VITE_DATA_MODE || 'api').trim().toLowerCase()

  if (isProduction && rawMode === 'mock') {
    throw new Error(
      '[Cirvia Admin] VITE_DATA_MODE=mock bị chặn trên bản build production. Vui lòng sử dụng VITE_DATA_MODE=api.'
    )
  }

  const dataMode: DataMode = rawMode === 'mock' ? 'mock' : 'api'
  const configuredUrl = (rawEnv.VITE_API_BASE_URL || '').trim().replace(/\/+$/, '')
  const apiBaseUrl = configuredUrl || 'http://localhost:8888/api/v1'

  return {
    apiBaseUrl,
    dataMode,
    isProduction
  }
}

export const env = resolveAdminEnv()
