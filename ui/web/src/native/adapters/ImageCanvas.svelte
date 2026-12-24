<!-- ImageCanvas in a parity scenario: its `src` may be a list of pieces, so an image fits the line standard. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import ImageCanvas from "../../lib/components/ImageCanvas.svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { src: string | string[]; alt: string });
  const src = $derived(Array.isArray(given.src) ? given.src.join("") : given.src);
</script>

<ImageCanvas {...given} {src} />
