<template>
  <AdminStatusTag :label="status === 'ACTIVE' ? 'Hoạt động' : 'Tạm khóa'" :severity="status === 'ACTIVE' ? 'success' : 'danger'" />
</template>
<script setup lang="ts">
import AdminStatusTag from '@/shared/components/AdminStatusTag.vue'
import type { UserStatus } from '@/features/auth/domain/models/user'
defineProps<{ status: UserStatus }>()
</script>
