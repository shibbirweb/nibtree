<!-- CommandPalette in a parity scenario: its slots as the palette's snippets, and each item's `fileIcon` turned into
     the view the app's resolver would pass (parity/fileIconViews.ts). The popup is `position: fixed`, so the box
     around it has layout containment: it is placed in that box (the parity frame's), not in the window. `inert` keeps
     the focus and its caret out of the field: the Swift picture shows it at rest. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import CommandPalette from "../../lib/components/CommandPalette.svelte";
  import type { PaletteItem } from "../../lib/logic/palette";
  import { fileIconView } from "../parity/fileIconViews";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Slots = "head" | "scopes" | "fieldStart" | "fieldEnd" | "results" | "rowEnd" | "replace" | "footer";
  type Given = Omit<ComponentProps<typeof CommandPalette>, Slots | "field"> & { field?: boolean };
  // `field: true` stands for the binding, which JSON cannot hold.
  const given = $derived.by(() => {
    const { field: _field, ...rest } = (node.props ?? {}) as unknown as Given;
    return rest;
  });
  const items = $derived(
    (given.items ?? []).map((item): PaletteItem =>
      item.fileIcon === undefined
        ? item
        : { ...item, fileIcon: fileIconView(item.fileIcon as unknown as Record<string, string> | null) },
    ),
  );
  const slots = $derived(node.slots ?? {});
</script>

{#snippet drawn(nodes: NodeData[])}{#each nodes as child, index (index)}<Render node={child} />{/each}{/snippet}
{#snippet head()}{@render drawn(slots.head ?? [])}{/snippet}
{#snippet scopes()}{@render drawn(slots.scopes ?? [])}{/snippet}
{#snippet fieldStart()}{@render drawn(slots.fieldStart ?? [])}{/snippet}
{#snippet fieldEnd()}{@render drawn(slots.fieldEnd ?? [])}{/snippet}
{#snippet results()}{@render drawn(slots.results ?? [])}{/snippet}
{#snippet rowEnd()}{@render drawn(slots.rowEnd ?? [])}{/snippet}
{#snippet replace()}{@render drawn(slots.replace ?? [])}{/snippet}
{#snippet footer()}{@render drawn(slots.footer ?? [])}{/snippet}

<div class="window" inert>
  <CommandPalette
    {...given}
    {items}
    head={slots.head ? head : undefined}
    scopes={slots.scopes ? scopes : undefined}
    fieldStart={slots.fieldStart ? fieldStart : undefined}
    fieldEnd={slots.fieldEnd ? fieldEnd : undefined}
    results={slots.results ? results : undefined}
    rowEnd={slots.rowEnd ? rowEnd : undefined}
    replace={slots.replace ? replace : undefined}
    footer={slots.footer ? footer : undefined}
  />
</div>

<style>
  .window {
    position: absolute;
    inset: 0;
    contain: layout;
  }
</style>
