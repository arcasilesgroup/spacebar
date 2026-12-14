<!-- A small Vue component, enough of the language to colour. -->
<script setup lang="ts">
import { computed } from "vue";

const props = defineProps<{ text: string; limit?: number }>();

const words = computed(() => {
  const counts = new Map<string, number>();
  for (const word of props.text.split(/\s+/)) {
    counts.set(word, (counts.get(word) ?? 0) + 1);
  }
  return [...counts.entries()].slice(0, props.limit ?? 3);
});
</script>

<template>
  <ul class="words">
    <li v-for="[word, count] in words" :key="word">
      <strong>{{ word }}</strong> — {{ count }}
    </li>
  </ul>
</template>

<style scoped>
.words {
  list-style: none;
  border-block-end: 3px solid #f9be4a;
}
</style>
