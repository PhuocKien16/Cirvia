<template><AdminStatusTag :label="visibilityLabel(value)" :severity="value === 'PUBLISHED' ? 'success' : value === 'HIDDEN' ? 'warn' : 'secondary'" /></template>
<script setup lang="ts">
import AdminStatusTag from '@/shared/components/AdminStatusTag.vue'
import type { ContentVisibility } from '@/features/posts/domain/post'
import { visibilityLabel } from '@/shared/utils/content-format'
defineProps<{ value: ContentVisibility }>()
</script>
