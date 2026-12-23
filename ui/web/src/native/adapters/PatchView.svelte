<!-- PatchView in a parity scenario: its `patch` may be a list of lines, so a long patch fits the line standard. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import PatchView from "../../lib/components/PatchView.svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { patch?: string | string[]; label: string });
  const patch = $derived(Array.isArray(given.patch) ? given.patch.join("\n") : given.patch);
</script>

<PatchView {...given} {patch} />
