<!-- FindBar in a parity scenario. A scenario's JSON cannot hold a function, so `selectAll: true` and `exclude: true`
     stand for `onselectall` and `onexclude`, which show their buttons. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import FindBar from "../../lib/components/FindBar.svelte";
  import type { FindBarProps } from "../../lib/logic/findBar";

  let { node }: { node: NodeData } = $props();
  type Given = FindBarProps & { selectAll?: boolean; exclude?: boolean };
  const { selectAll, exclude, ...given } = $derived((node.props ?? {}) as unknown as Given);
</script>

<FindBar {...given} onselectall={selectAll ? () => {} : undefined} onexclude={exclude ? () => {} : undefined} />
