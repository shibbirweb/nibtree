<!-- MarkdownView in a parity scenario: its `source` may be a list of lines, so a long text fits the line standard. The
     page sits in a plain block, as in the app: as a flex item its auto margins would make it only as wide as its
     text. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MarkdownView from "../../lib/components/MarkdownView.svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { source: string | string[]; label: string });
  const source = $derived(Array.isArray(given.source) ? given.source.join("\n") : given.source);
</script>

<div>
  <MarkdownView {...given} {source} />
</div>
