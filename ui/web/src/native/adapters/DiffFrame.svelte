<!-- DiffFrame in a parity scenario. Its `original` and `modified` slots go into the body as a CodeMirror MergeView's
     sides (inline: `modified` alone, as one editor), `findOriginal` and `findModified` into the find bar hosts, and
     `overview` beside the panes, where the app puts its ruler. `apply: true` and `revert: true` stand for `onapply`
     and `onrevert`, as JSON holds no functions. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import DiffFrame, { type DiffFrameParts } from "../../lib/components/DiffFrame.svelte";
  import type { Component, ComponentProps } from "svelte";

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  type Given = ComponentProps<typeof DiffFrame> & { apply?: boolean; revert?: boolean };
  const { apply, revert, ...given } = $derived((node.props ?? {}) as unknown as Given);
  const slots = $derived<Record<string, NodeData[]>>(node.slots ?? {});

  let parts = $state.raw<DiffFrameParts | null>(null);

  /** Moves the element into `host` once the frame has handed it over. */
  function into(element: HTMLElement, host: HTMLElement | undefined): { update(host: HTMLElement | undefined): void } {
    const place = (target: HTMLElement | undefined): void => {
      target?.append(element);
    };
    place(host);
    return { update: place };
  }
</script>

{#snippet slot(name: string)}
  {#each slots[name] ?? [] as child, index (index)}<Render node={child} />{/each}
{/snippet}

<DiffFrame
  {...given}
  onapply={apply ? () => {} : undefined}
  onrevert={revert ? () => {} : undefined}
  onready={(ready) => {
    parts = ready;
  }}
/>
<div hidden data-waiting={parts === null || undefined}>
  {#if given.layout === "inline"}
    <div class="cm-editor side" use:into={parts?.body}>{@render slot("modified")}</div>
  {:else}
    <div class="cm-mergeView" use:into={parts?.body}>
      <div class="cm-mergeViewEditors sides">
        <div class="cm-mergeViewEditor side">{@render slot("original")}</div>
        <div class="cm-mergeViewEditor side">{@render slot("modified")}</div>
      </div>
    </div>
  {/if}
  {#if slots.findOriginal}
    <div class="cm-panels" use:into={parts?.findOriginal}>{@render slot("findOriginal")}</div>
  {/if}
  {#if slots.findModified}
    <div class="cm-panels" use:into={parts?.findModified}>{@render slot("findModified")}</div>
  {/if}
  {#if slots.overview}
    <div class="overview" use:into={parts?.body}>{@render slot("overview")}</div>
  {/if}
</div>

<style>
  /* What CodeMirror's own theme gives a MergeView, and columns as in the rest of the app. */
  .sides {
    display: flex;
    align-items: stretch;
    height: 100%;
  }

  .side {
    display: flex;
    flex-direction: column;
    flex: 1 1 0;
    min-width: 0;
    overflow: hidden;
  }

  .overview {
    position: absolute;
    top: 0;
    right: 0;
    bottom: 0;
    display: flex;
    flex-direction: column;
    width: var(--diff-frame-ruler);
  }
</style>
