<template>
  <header class="page-heading">
    <div class="page-heading-copy">
      <p v-if="eyebrow" class="eyebrow">{{ eyebrow }}</p>
      <div class="page-heading-title-row">
        <h1 :id="titleId">{{ title }}</h1>
        <slot name="badge" />
      </div>
      <p v-if="subtitle" class="supporting">{{ subtitle }}</p>
    </div>
    <div v-if="$slots.actions" class="page-heading-actions">
      <slot name="actions" />
    </div>
  </header>
</template>

<script setup lang="ts">
defineProps<{
  title: string
  titleId: string
  subtitle?: string
  eyebrow?: string
}>()
</script>
