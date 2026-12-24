<!-- MergeConnector in a parity scenario. A scenario's JSON cannot hold a function, so `apply: true`, `ignore: true` and
     `revert: true` stand for `onapply`, `onignore` and `onrevert`, which show their buttons. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MergeConnector, {
    type ConnectorColors,
    type ConnectorRibbon,
  } from "../../lib/components/MergeConnector.svelte";

  let { node }: { node: NodeData } = $props();
  interface Given {
    ribbons: ConnectorRibbon[];
    side: "left" | "right";
    applyTitle?: string | null;
    revertTitle?: string | null;
    colors?: ConnectorColors;
    apply?: boolean;
    ignore?: boolean;
    revert?: boolean;
  }
  const { apply, ignore, revert, ...given } = $derived((node.props ?? {}) as unknown as Given);
</script>

<MergeConnector
  {...given}
  onapply={apply ? () => {} : undefined}
  onignore={ignore ? () => {} : undefined}
  onrevert={revert ? () => {} : undefined}
/>
