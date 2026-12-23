<!-- Notification in a parity scenario. A scenario's JSON cannot hold a function, so `closable: true` stands for an
     `ondismiss`, which keeps the close button's room (the button shows under the pointer). -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Notification from "../../lib/components/Notification.svelte";
  import type { ComponentProps } from "svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as ComponentProps<typeof Notification> & { closable?: boolean });
  const { closable, ...rest } = $derived(given);
</script>

<Notification {...rest} ondismiss={closable ? () => {} : undefined} />
