<!-- MergeView in a parity scenario: its `left`, `result` and `right` may be lists of lines, so long code fits the line
     standard. `apply: true` and `ignore: true` stand for `onapply` and `onignore`, as JSON holds no functions. The page
     is marked as waiting until the language has loaded, the editors are built and the ribbons are measured. -->
<script lang="ts">
  import { onMount, type ComponentProps } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MergeView from "../../lib/components/MergeView.svelte";
  import { languageSupport } from "../../lib/editor/languages";

  type Text = string | string[];
  type Given = Omit<ComponentProps<typeof MergeView>, "left" | "result" | "right"> & {
    left: Text;
    result: Text;
    right: Text;
    apply?: boolean;
    ignore?: boolean;
  };

  let { node }: { node: NodeData } = $props();
  const { left, result, right, apply, ignore, ...given } = $derived((node.props ?? {}) as unknown as Given);
  const joined = (text: Text): string => (Array.isArray(text) ? text.join("\n") : text);

  let waiting = $state(true);

  async function settle(): Promise<void> {
    await languageSupport(given.language ?? "plain");
    // The editors measure their lines in one frame, and the ribbons follow in another.
    for (let frame = 0; frame < 4; frame += 1) {
      await new Promise((done) => requestAnimationFrame(done));
    }
    waiting = false;
  }

  onMount(() => {
    void settle();
  });
</script>

<div class="holder" data-waiting={waiting || undefined}>
  <MergeView
    {...given}
    left={joined(left)}
    result={joined(result)}
    right={joined(right)}
    onapply={apply ? () => {} : undefined}
    onignore={ignore ? () => {} : undefined}
  />
</div>

<style>
  .holder {
    display: contents;
  }
</style>
