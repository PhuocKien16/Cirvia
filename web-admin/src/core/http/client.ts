import axios from 'axios'
import { env } from '../config/env'
import { AppError } from '../errors/app-error'

export const httpClient = axios.create({
  baseURL: env.apiBaseUrl,
  headers: {
    'Content-Type': 'application/json'
  },
  timeout: 10000
})

httpClient.interceptors.request.use((config) => {
  const token = sessionStorage.getItem('cirvia_admin_token') || localStorage.getItem('cirvia_admin_token')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

httpClient.interceptors.response.use(
  (response) => response,
  (error) => {
    if (error.response?.data) {
      const { code, message, fieldErrors } = error.response.data
      return Promise.reject(new AppError(message || 'Request failed', code || 'HTTP_ERROR', fieldErrors))
    }
    return Promise.reject(new AppError(error.message || 'Network error', 'NETWORK_ERROR'))
  }
)
