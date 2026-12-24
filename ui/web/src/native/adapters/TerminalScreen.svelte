<!-- TerminalScreen in a parity scenario: its children as the overlays. `retry: true` stands for `onretry`, as JSON
     holds no functions. No terminal is opened in it. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import TerminalScreen from "../../lib/components/TerminalScreen.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = ComponentProps<typeof TerminalScreen> & { retry?: boolean };
  const { retry, ...given } = $derived((node.props ?? {}) as unknown as Given);
</script>

<TerminalScreen {...given} onretry={retry ? () => {} : undefined}>
  {#each node.children ?? [] as child, index (index)}<Render node={child} />{/each}
</TerminalScreen>
