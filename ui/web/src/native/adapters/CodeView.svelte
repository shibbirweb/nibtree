<!-- CodeView in a parity scenario: its `source` may be a list of lines, so long code fits the line standard. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import CodeView from "../../lib/components/CodeView.svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { source: string | string[] });
  const source = $derived(Array.isArray(given.source) ? given.source.join("\n") : given.source);
</script>

<CodeView {...given} {source} />
