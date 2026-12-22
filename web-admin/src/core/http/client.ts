import axios from 'axios'
import { env } from '../config/env'
import { AppError } from '../errors/app-error'
import { notifySessionExpired, sessionGeneration, TOKEN_KEY } from './session-events'

const requests = new WeakMap<object, number>()

export function normalizeHttpFailure(error: unknown): AppError {
  if (error instanceof AppError) {
    return error
  }
  if (!axios.isAxiosError(error)) {
    const msg = error instanceof Error ? error.message : 'Đã xảy ra lỗi không xác định.'
    return new AppError(msg, 'UNKNOWN_ERROR')
  }

  if (error.config) assertCurrent(error.config)
  const response = error.response
  if (!response) {
    return new AppError(
      'Không thể kết nối máy chủ quản trị. Vui lòng kiểm tra kết nối mạng hoặc trạng thái Backend.',
      'NETWORK_ERROR'
    )
  }

  const status = response.status
  const payload =
    response.data && typeof response.data === 'object'
      ? (response.data as {
          code?: string
          message?: string
          fieldErrors?: Array<{ field: string; message: string }>
        })
      : {}
  const authErrorHeader = String(response.headers?.['x-cirvia-auth-error'] ?? '')
  const requestUrl = String(error.config?.url ?? '')
  const isLoginCall = requestUrl.includes('/auth/login')
  const isLogoutCall = requestUrl.includes('/auth/logout')
  const hasStoredToken = Boolean(
    typeof window !== 'undefined' &&
      sessionStorage.getItem(TOKEN_KEY)
  )

  const isSessionExpired =
    !isLoginCall &&
    !isLogoutCall &&
    (status === 401 || (status === 403 && authErrorHeader === 'SESSION_REQUIRED'))

  if (isSessionExpired) {
    if (hasStoredToken) {
      notifySessionExpired('Phiên quản trị đã hết hạn hoặc không còn hiệu lực. Vui lòng đăng nhập lại.')
    }
    return new AppError(
      payload.message || 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      'UNAUTHORIZED',
      payload.fieldErrors,
      401
    )
  }

  if (status === 403) {
    return new AppError(
      payload.message || 'Tài khoản không đủ quyền thực hiện thao tác quản trị này.',
      'PERMISSION_DENIED',
      payload.fieldErrors,
      403
    )
  }

  if (status === 404) {
    return new AppError(
      payload.message || 'Không tìm thấy dữ liệu yêu cầu.',
      payload.code || 'NOT_FOUND',
      payload.fieldErrors,
      404
    )
  }

  if (status === 409) {
    return new AppError(
      payload.message || 'Dữ liệu vừa thay đổi bởi thao tác khác. Vui lòng tải lại.',
      payload.code || 'CONFLICT',
      payload.fieldErrors,
      409
    )
  }

  if (status >= 500) {
    return new AppError(
      payload.message || 'Máy chủ quản trị gặp sự cố tạm thời. Vui lòng thử lại sau.',
      payload.code || 'SERVER_ERROR',
      payload.fieldErrors,
      status
    )
  }

  return new AppError(
    payload.message || 'Yêu cầu không hợp lệ.',
    payload.code || 'HTTP_ERROR',
    payload.fieldErrors,
    status
  )
}

export const httpClient = axios.create({
  baseURL: env.apiBaseUrl,
  headers: {
    'Content-Type': 'application/json'
  },
  timeout: 12000
})

function assertCurrent(config: object) {
  const generation = requests.get(config)
  if (generation !== undefined && generation !== sessionGeneration()) {
    throw new AppError('Yêu cầu thuộc phiên quản trị trước.', 'STALE_SESSION')
  }
}

// Capture session identity synchronously, even for same-tick requests.
httpClient.interceptors.request.use((config) => {
  requests.set(config, sessionGeneration())
  const token = sessionStorage.getItem(TOKEN_KEY)
  if (token && config.url !== '/auth/login' && config.url !== '/auth/logout') {
    config.headers.Authorization = 'Bearer ' + token
  }
  return config
}, undefined, { synchronous: true })

httpClient.interceptors.response.use(
  (response) => {
    assertCurrent(response.config)
    // Several legacy repositories accept all statuses for domain-specific error handling.
    if (response.status === 401 || response.status === 403) {
      throw normalizeHttpFailure(new axios.AxiosError(
        'Access denied', undefined, response.config, response.request, response
      ))
    }
    return response
  },
  (error) => Promise.reject(normalizeHttpFailure(error))
)
