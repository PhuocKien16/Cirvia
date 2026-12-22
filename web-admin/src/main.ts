import { createApp } from 'vue'
import { createPinia } from 'pinia'
import PrimeVue from 'primevue/config'
import ToastService from 'primevue/toastservice'
import Tooltip from 'primevue/tooltip'
import { AdminPreset } from './shared/styles/admin-preset'
import { initAdminTheme } from './shared/application/use-theme'
import App from './app/App.vue'
import router from './app/router'

import './shared/styles/main.css'
import 'primeicons/primeicons.css'

initAdminTheme()

const app = createApp(App)

app.use(createPinia())
app.use(ToastService)
app.use(router)
app.directive('tooltip', Tooltip)
app.use(PrimeVue, {
  theme: {
    preset: AdminPreset,
    options: { darkModeSelector: '.dark-theme' }
  }
})

app.mount('#app')
