<template>
  <Message severity="error" :closable="false" class="data-error">
    <p>{{ message }}</p>
    <Button :label="needsLogin ? 'Đăng nhập lại' : 'Thử lại'" :icon="needsLogin ? 'pi pi-sign-in' : 'pi pi-refresh'" size="small" severity="secondary" :loading="busy" @click="act" />
  </Message>
</template>
<script setup lang="ts">
import Button from 'primevue/button'
import Message from 'primevue/message'
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuth } from '@/features/auth/application/use-auth'
const props = defineProps<{ message: string; needsLogin: boolean }>()
const emit = defineEmits<{ retry: [] }>()
const busy = ref(false)
const auth = useAuth(), router = useRouter()
async function act() {
  if (!props.needsLogin) { emit('retry'); return }
  if (busy.value) return
  busy.value = true
  try { await auth.logout(); await router.replace('/login') } finally { busy.value = false }
}
</script>
