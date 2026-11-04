export const env = {
  apiBaseUrl: import.meta.env.VITE_API_BASE_URL || 'http://localhost:8080/api/v1',
  dataMode: (import.meta.env.VITE_DATA_MODE || 'mock') as 'api' | 'mock'
}

