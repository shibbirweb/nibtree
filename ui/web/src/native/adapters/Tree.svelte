<!-- A Tree in a parity scenario: each of its nodes may have an `icon` and a `decoration`, which stand for `iconFor` and
     `decorate`, and the slots `detail-<id>` and `customIcon-<id>` draw a row's detail and icon. The renamed row stays
     renamed: a scenario's field must not close when the page loses the focus. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Tree from "../../lib/components/Tree.svelte";
  import type { IconName } from "../../lib/icons";
  import type { TreeDecoration, TreeNode } from "../../lib/logic/treeModel";
  import type { Component, ComponentProps } from "svelte";

  interface Entry extends TreeNode {
    children?: Entry[];
    icon?: IconName;
    decoration?: TreeDecoration;
  }

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as ComponentProps<typeof Tree<Entry>>);

  function hasSlot(name: string): boolean {
    return Object.keys(node.slots ?? {}).some((slot) => slot.startsWith(`${name}-`));
  }
</script>

{#snippet slot(name: string)}{#each node.slots?.[name] ?? [] as child, index (index)}<Render
      node={child}
    />{/each}{/snippet}
{#snippet detail(entry: Entry)}{@render slot(`detail-${entry.id}`)}{/snippet}
{#snippet customIcon(entry: Entry)}{@render slot(`customIcon-${entry.id}`)}{/snippet}

<Tree
  label={given.label}
  nodes={given.nodes ?? []}
  expanded={given.expanded}
  selected={given.selected}
  multiple={given.multiple}
  selection={given.selection}
  focused={given.focused}
  height={given.height}
  bind:renaming={() => given.renaming ?? null, () => {}}
  reveal={given.reveal}
  draggable={given.draggable}
  dropRoot={given.dropRoot}
  empty={given.empty}
  iconFor={(entry) => entry.icon ?? (entry.children ? "folder" : "file")}
  decorate={(entry) => entry.decoration ?? null}
  detail={hasSlot("detail") ? detail : undefined}
  customIcon={hasSlot("customIcon") ? customIcon : undefined}
/>
