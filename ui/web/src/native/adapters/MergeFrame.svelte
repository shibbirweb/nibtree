<!-- MergeFrame in a parity scenario. Its `left`, `result` and `right` slots go into the panes, where the app builds its
     editors. `apply: true`, `ignore: true` and `revert: true` stand for `onapply`, `onignore` and `onrevert`, as JSON
     holds no functions. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MergeFrame, { type MergeFrameParts } from "../../lib/components/MergeFrame.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = ComponentProps<typeof MergeFrame> & { apply?: boolean; ignore?: boolean; revert?: boolean };
  const { apply, ignore, revert, ...given } = $derived((node.props ?? {}) as unknown as Given);
  const slots = $derived<Record<string, NodeData[]>>(node.slots ?? {});
  const SIDES = ["left", "result", "right"] as const;

  let parts = $state.raw<MergeFrameParts | null>(null);

  /** Moves the element into `host` once the frame has handed it over. */
  function into(element: HTMLElement, host: HTMLElement | undefined): { update(host: HTMLElement | undefined): void } {
    const place = (target: HTMLElement | undefined): void => {
      target?.append(element);
    };
    place(host);
    return { update: place };
  }
</script>

<MergeFrame
  {...given}
  onapply={apply ? () => {} : undefined}
  onignore={ignore ? () => {} : undefined}
  onrevert={revert ? () => {} : undefined}
  onready={(ready) => {
    parts = ready;
  }}
/>
<div hidden data-waiting={parts === null || undefined}>
  {#each SIDES as side (side)}
    <div class="cm-editor pane-column" use:into={parts?.[side]}>
      {#each slots[side] ?? [] as child, index (index)}<Render node={child} />{/each}
    </div>
  {/each}
</div>

<style>
  /* A column, as in the rest of the app; the frame gives it the pane's height. */
  .pane-column {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }
</style>
