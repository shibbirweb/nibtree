<!-- The scenario at its width on the theme's panel color, marked ready once fonts and pictures are loaded. -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { Scenario } from "../../../swift/scripts/parity/scenario";
  import ScenarioNode from "./ScenarioNode.svelte";
  import { nothingWaiting } from "./waiting";

  let { scenario }: { scenario: Scenario | null } = $props();
  let ready = $state(false);
  let frame = $state<HTMLDivElement | null>(null);

  /** Every image decoded (or failed), and a frame for a component that sizes itself once its image has loaded. */
  async function picturesLoaded(): Promise<void> {
    if (document.images.length > 0) {
      await Promise.all(Array.from(document.images, (image) => image.decode().catch(() => undefined)));
      await new Promise((done) => requestAnimationFrame(done));
      Array.from(document.images, dropOldScrollBars);
    }
  }

  /** An image has its full size until it has loaded and is scaled, so the box that scrolls it shows scroll bars for a
   *  moment, and WebKit keeps them when the scaled image fits exactly. Laying the box out anew drops them. */
  function dropOldScrollBars(image: HTMLImageElement): void {
    const box = image.parentElement;
    if (box && getComputedStyle(box).overflowX === "auto") {
      box.style.display = "none";
      box.getBoundingClientRect();
      box.style.display = "";
    }
  }

  onMount(() => {
    void document.fonts.ready
      .then(() => (frame ? nothingWaiting(frame) : undefined))
      .then(picturesLoaded)
      .then(() => (ready = true));
  });
</script>

{#if scenario}
  <div
    id="frame"
    bind:this={frame}
    class="frame"
    style:width="{scenario.width}px"
    style:height={scenario.height ? `${scenario.height}px` : null}
    data-ready={ready || undefined}
  >
    <ScenarioNode node={scenario.node} />
  </div>
{:else}
  <p>Unknown scenario.</p>
{/if}

<style>
  /* A column like Stack, which holds almost every component in the app: its children are flex items, so a Text's
     span lays out as a block with its own line box (no strut from this frame's font). */
  /* Playwright shoots an element rounded up to whole CSS pixels; the sliver below the frame shows the page, which
     has the frame's color so it does not count as a difference. The Swift side pads its picture the same way. */
  :global(body) {
    background: var(--panel);
  }

  /* Positioned, so a component placed in its parent (SplitHandle) lands in the frame, as Swift's does. */
  .frame {
    position: relative;
    display: flex;
    flex-direction: column;
    background: var(--panel);
  }
</style>
