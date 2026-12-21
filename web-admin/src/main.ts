import { createApp } from 'vue'
import { createPinia } from 'pinia'
import PrimeVue from 'primevue/config'
import ToastService from 'primevue/toastservice'
import { AdminPreset } from './shared/styles/admin-preset'
import App from './app/App.vue'
import router from './app/router'

import './shared/styles/main.css'
import 'primeicons/primeicons.css'

const app = createApp(App)

app.use(createPinia())
app.use(ToastService)
app.use(router)
app.use(PrimeVue, {
  theme: {
    preset: AdminPreset,
    options: { darkModeSelector: false }
  }
})

app.mount('#app')

