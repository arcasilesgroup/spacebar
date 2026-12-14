<!-- A small Svelte component, enough of the language to colour. -->
<script lang="ts">
  export let text: string;
  export let limit = 3;

  $: counts = new Map(
    text.split(/\s+/).map((word) => [word.toLowerCase(), 1] as const)
  );
  $: words = [...counts.keys()].slice(0, limit);
</script>

<section class="words">
  {#each words as word, index (word)}
    <p class:first={index === 0}>{word}</p>
  {:else}
    <p>No words.</p>
  {/each}
</section>

<style>
  .words p {
    color: #272727;
  }
  .words p.first {
    border-block-end: 3px solid #f9be4a;
  }
</style>
