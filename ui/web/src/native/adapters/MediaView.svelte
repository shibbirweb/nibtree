<!-- MediaView in a parity scenario: its `src` may be a list of pieces, so an image fits the line standard, and its
     `actions` slot holds the buttons. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MediaView from "../../lib/components/MediaView.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = Omit<ComponentProps<typeof MediaView>, "src" | "actions"> & { src?: string | string[] };
  const given = $derived((node.props ?? {}) as unknown as Given);
  const src = $derived(Array.isArray(given.src) ? given.src.join("") : given.src);
</script>

<MediaView {...given} {src}>
  {#snippet actions()}{#each node.slots?.actions ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
</MediaView>
