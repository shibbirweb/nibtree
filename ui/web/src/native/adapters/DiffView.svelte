<!-- DiffView in a parity scenario: its `original` and `modified` may be lists of lines, so long code fits the line
     standard. The page is marked as waiting until the language has loaded and both sides are lined up. -->
<script lang="ts">
  import { onMount, type ComponentProps } from "svelte";
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import DiffView from "../../lib/components/DiffView.svelte";
  import { languageSupport } from "../../lib/editor/languages";

  type Text = string | string[];
  type Given = Omit<ComponentProps<typeof DiffView>, "original" | "modified"> & { original: Text; modified: Text };

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);
  const joined = (text: Text): string => (Array.isArray(text) ? text.join("\n") : text);

  let waiting = $state(true);

  async function settle(): Promise<void> {
    await languageSupport(given.language ?? "plain");
    // CodeMirror measures its lines in one frame and adds the spacers in another.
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
  <DiffView {...given} original={joined(given.original)} modified={joined(given.modified)} />
</div>

<style>
  .holder {
    display: contents;
  }
</style>
