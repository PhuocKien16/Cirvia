export const env = {
  apiBaseUrl: import.meta.env.VITE_API_BASE_URL || 'http://localhost:8888/api/v1',
  dataMode: (import.meta.env.VITE_DATA_MODE || 'api') as 'api' | 'mock'
}

