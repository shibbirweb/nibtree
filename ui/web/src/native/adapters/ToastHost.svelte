<!-- ToastHost in a parity scenario. The toasts are `position: fixed`, so the box around them has layout containment:
     they sit in its corner (the parity frame's), not the window's. JSON holds no functions, so `ondismiss` does
     nothing. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import ToastHost from "../../lib/components/ToastHost.svelte";
  import type { ComponentProps } from "svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as ComponentProps<typeof ToastHost>);
</script>

<div class="window">
  <ToastHost {...given} ondismiss={() => {}} />
</div>

<style>
  .window {
    position: absolute;
    inset: 0;
    contain: layout;
  }
</style>
