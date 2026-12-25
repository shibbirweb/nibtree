<!-- PaletteRow in a parity scenario: the item's file icon name turned into the view the app's resolver would pass
     (parity/fileIconViews.ts), the rest of the item as given. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import PaletteRow from "../../lib/components/PaletteRow.svelte";
  import type { PaletteItem } from "../../lib/logic/palette";
  import { fileIconView } from "../parity/fileIconViews";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props?.item ?? {}) as unknown as Record<string, unknown>);
  const item = $derived({
    ...given,
    fileIcon: given.fileIcon === undefined ? undefined : fileIconView(given.fileIcon as Record<string, string> | null),
  } as unknown as PaletteItem);
</script>

<PaletteRow {item} selected={node.props?.selected === true} />
