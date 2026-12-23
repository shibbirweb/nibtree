<!-- CrumbPopup in a parity scenario: each entry's `fileIcon` turned into the view the app's resolver would pass
     (parity/fileIconViews.ts); `fileIcon: null` stays the plain file icon. An `anchor` in JSON is the crumb's box in
     the frame, whose top left corner is the page's: an empty box there stands for the crumb. -->
<script lang="ts">
  import type { ComponentProps } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import CrumbPopup from "../../lib/components/CrumbPopup.svelte";
  import { fileIconView } from "../parity/fileIconViews";

  type Given = Omit<ComponentProps<typeof CrumbPopup>, "anchor" | "onpick"> & {
    anchor?: { left: number; top: number; width: number; height: number };
  };

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const entries = $derived(
    given.entries.map((entry) =>
      entry.fileIcon === undefined
        ? entry
        : { ...entry, fileIcon: fileIconView(entry.fileIcon as unknown as Record<string, string> | null) },
    ),
  );
  let crumb = $state<HTMLElement | null>(null);
</script>

{#if given.anchor}
  <div
    bind:this={crumb}
    class="crumb"
    style:left="{given.anchor.left}px"
    style:top="{given.anchor.top}px"
    style:width="{given.anchor.width}px"
    style:height="{given.anchor.height}px"
  ></div>
  {#if crumb}
    <CrumbPopup {...given} {entries} anchor={crumb} onpick={() => {}} />
  {/if}
{:else}
  <CrumbPopup {...given} {entries} anchor={null} onpick={() => {}} />
{/if}

<style>
  .crumb {
    position: absolute;
  }
</style>
