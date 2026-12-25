<!-- SessionTabs in a parity scenario. A scenario's JSON cannot hold a function, so `closable: true` stands for
     `onclose`, which shows the close buttons. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import SessionTabs from "../../lib/components/SessionTabs.svelte";
  import type { ComponentProps } from "svelte";

  let { node }: { node: NodeData } = $props();
  type Given = ComponentProps<typeof SessionTabs> & { closable?: boolean };
  const { closable, ...given } = $derived((node.props ?? {}) as unknown as Given);
</script>

<SessionTabs {...given} onclose={closable ? () => {} : undefined} />
