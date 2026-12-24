<!-- TabStrip in a parity scenario. A scenario's JSON cannot hold a function, so `closable: true` and `addable: true`
     stand for `onclose` and `onnew`, which show their buttons; its `trailing` slot follows the tabs. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import TabStrip from "../../lib/components/TabStrip.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = ComponentProps<typeof TabStrip> & { closable?: boolean; addable?: boolean };
  const { closable, addable, ...given } = $derived((node.props ?? {}) as unknown as Given);
</script>

<TabStrip {...given} onclose={closable ? () => {} : undefined} onnew={addable ? () => {} : undefined}>
  {#snippet trailing()}{#each node.slots?.trailing ?? [] as child, index (index)}<Render
        node={child}
      />{/each}{/snippet}
</TabStrip>
