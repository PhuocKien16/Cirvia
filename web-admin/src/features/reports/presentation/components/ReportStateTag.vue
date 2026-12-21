<template><Tag :value="reportStateLabel(state)" :severity="state === 'PENDING' ? 'warn' : state === 'RESOLVED' ? 'success' : state === 'REVIEWED' ? 'info' : 'secondary'" /></template>
<script setup lang="ts">
import Tag from 'primevue/tag'
import { reportStateLabel, type ReportState } from '../../domain/report'
defineProps<{ state: ReportState }>()
</script>
