<!-- TreeRow in a parity scenario: its `detail` and `customIcon` slots as its snippets, and handlers that do nothing,
     which a scenario's JSON cannot hold. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import TreeRow from "../../lib/components/TreeRow.svelte";
  import type { IconName } from "../../lib/icons";
  import type { TreeDecoration, TreeNode, TreeRow as TreeRowData } from "../../lib/logic/treeModel";
  import type { Component } from "svelte";

  interface Given {
    row: TreeRowData<TreeNode>;
    icon?: IconName | null;
    selected?: boolean;
    focused?: boolean;
    decoration?: TreeDecoration;
    renaming?: boolean;
    dropTarget?: boolean;
  }

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
</script>

{#snippet detail()}{#each node.slots?.detail ?? [] as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet customIcon()}{#each node.slots?.customIcon ?? [] as child, index (index)}<Render
      node={child}
    />{/each}{/snippet}

<TreeRow
  row={given.row}
  icon={given.icon ?? null}
  selected={given.selected ?? false}
  focused={given.focused ?? false}
  decoration={given.decoration ?? null}
  renaming={given.renaming ?? false}
  dropTarget={given.dropTarget ?? false}
  detail={node.slots?.detail ? detail : undefined}
  customIcon={node.slots?.customIcon ? customIcon : undefined}
  onclick={() => {}}
  ondblclick={() => {}}
  oncontextmenu={() => {}}
  onrename={() => {}}
  onpointerdown={() => {}}
/>
