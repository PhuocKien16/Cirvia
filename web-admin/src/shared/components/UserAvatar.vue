<template>
  <Avatar :image="failed ? undefined : source" :label="source && !failed ? undefined : initial" :aria-label="user.displayName" :size="size" shape="circle" @error="failed = true" />
</template>
<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import Avatar from 'primevue/avatar'
import { env } from '@/core/config/env'
const props = defineProps<{ user: { displayName: string; avatarId?: string | null }; size?: 'normal' | 'large' | 'xlarge' }>()
const failed = ref(false)
const initial = computed(() => Array.from(props.user.displayName.trim())[0]?.toUpperCase() || '?')
const source = computed(() => {
  if (!props.user.avatarId) return undefined
  try {
    const api = new URL(env.apiBaseUrl, window.location.origin)
    const url = new URL(props.user.avatarId, api.origin)
    return ['http:', 'https:'].includes(url.protocol) ? url.href : undefined
  } catch { return undefined }
})
watch(source, () => { failed.value = false })
</script>
