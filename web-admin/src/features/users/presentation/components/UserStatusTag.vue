<template>
  <Tag :value="status === 'ACTIVE' ? 'Hoạt động' : 'Tạm khóa'" :severity="status === 'ACTIVE' ? 'success' : 'danger'" />
</template>
<script setup lang="ts">
import Tag from 'primevue/tag'
import type { UserStatus } from '@/features/auth/domain/models/user'
defineProps<{ status: UserStatus }>()
</script>
