<!-- MediaCompare in a parity scenario: a side's `src` may be a list of pieces, so an image fits the line standard. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import MediaCompare from "../../lib/components/MediaCompare.svelte";
  import type { ComponentProps } from "svelte";

  type Props = ComponentProps<typeof MediaCompare>;
  type Side = Props["sides"][number];
  type GivenSide = Omit<Side, "src"> & { src?: string | string[] };

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as { sides: [GivenSide, GivenSide]; zoom?: number | null });

  function joined(side: GivenSide): Side {
    return { ...side, src: Array.isArray(side.src) ? side.src.join("") : side.src };
  }

  const sides = $derived<Props["sides"]>([joined(given.sides[0]), joined(given.sides[1])]);
</script>

<MediaCompare {sides} zoom={given.zoom ?? null} />
