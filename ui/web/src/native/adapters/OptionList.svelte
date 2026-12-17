<!-- An OptionList in a parity scenario: its options are `{ id, name }` records keyed by `id`, and its `option` slot is
     a template drawn for each option, `$name` in its texts replaced by the option's name. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import OptionList from "../../lib/components/OptionList.svelte";
  import type { Component } from "svelte";

  interface Entry {
    id: string;
    name: string;
  }

  interface Given {
    groups?: { label: string; options: Entry[] }[];
    value?: string | null;
    label?: string;
  }

  // ScenarioNode passes itself in, so this file does not import it (it imports this one).
  let { node, Render }: { node: NodeData; Render: Component<{ node: NodeData }> } = $props();
  const given = $derived((node.props ?? {}) as unknown as Given);

  function filled(template: NodeData, name: string): NodeData {
    return {
      ...template,
      text: template.text?.replaceAll("$name", name),
      children: template.children?.map((child) => filled(child, name)),
    };
  }
</script>

<OptionList
  groups={given.groups ?? []}
  optionKey={(entry: Entry) => entry.id}
  value={given.value ?? null}
  label={given.label ?? ""}
>
  {#snippet option(entry: Entry)}{#each node.slots?.option ?? [] as child, index (index)}<Render
        node={filled(child, entry.name)}
      />{/each}{/snippet}
</OptionList>
