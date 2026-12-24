<!-- TerminalView in a parity scenario: `output` is what a shell wrote, by lines, `retry: true` stands for `onretry`,
     and its children are the overlays. The page is marked as waiting until xterm has loaded and drawn the output. -->
<script lang="ts">
  import type { Terminal } from "@xterm/xterm";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import TerminalView from "../../lib/components/TerminalView.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = ComponentProps<typeof TerminalView> & { output?: string[]; retry?: boolean };
  const { output, retry, ...given } = $derived((node.props ?? {}) as unknown as Given);

  let waiting = $state(true);

  async function settle(terminal: Terminal): Promise<void> {
    await new Promise<void>((done) => terminal.write((output ?? []).join("\r\n"), done));
    for (let frame = 0; frame < 3; frame += 1) {
      await new Promise((done) => requestAnimationFrame(done));
    }
    waiting = false;
  }
</script>

<div class="holder" data-waiting={waiting || undefined}>
  <TerminalView {...given} onready={(terminal) => void settle(terminal)} onretry={retry ? () => {} : undefined}>
    {#each node.children ?? [] as child, index (index)}<Render node={child} />{/each}
  </TerminalView>
</div>

<style>
  .holder {
    display: contents;
  }
</style>
