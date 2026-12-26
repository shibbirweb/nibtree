<script lang="ts">
  import { onMount } from "svelte";
  let { name = "you", items }: Props = $props();
  let count: number = 1;
  let { a, b: c, ...rest } = $props();
  const total = $derived(items.length * 2);
</script>

<h1 class="title" class:open={isOpen}>Hello {name}</h1>
{#each items as item (item.id)}
  <Row {item} on:click={() => pick(item)} bind:value={total} />
{:else}
  <p>Nothing &amp; no one</p>
{/each}

<style>
  .title { color: var(--accent); }
</style>
