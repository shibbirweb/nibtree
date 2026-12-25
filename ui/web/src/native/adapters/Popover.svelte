<!-- Popover in a parity scenario: its `trigger` slot as the trigger, which opens nothing here (`open` is a prop), and
     its children as the panel's content. A `layer="window"` panel is placed in the page's window, whose top left corner
     is the parity frame's. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Popover from "../../lib/components/Popover.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = Omit<ComponentProps<typeof Popover>, "trigger" | "children">;
  const given = $derived((node.props ?? {}) as unknown as Given);
</script>

<Popover {...given}>
  {#snippet trigger()}{#each node.slots?.trigger ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
  {#each node.children ?? [] as child, index (index)}<Render node={child} />{/each}
</Popover>
