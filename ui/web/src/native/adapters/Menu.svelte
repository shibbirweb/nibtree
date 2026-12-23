<!-- Menu in a parity scenario. The menu is `position: fixed`, so the box around it has layout containment: `x` and `y`
     count from its corner (the parity frame's), not the window's. JSON holds no functions, so the commands and
     `onclose` do nothing. -->
<script lang="ts">
  import type { ScenarioNode as NodeData } from "../../../../swift/scripts/parity/scenario";
  import Menu from "../../lib/components/Menu.svelte";
  import type { MenuItem } from "../../lib/logic/menuModel";
  import type { ComponentProps } from "svelte";

  let { node }: { node: NodeData } = $props();
  const given = $derived((node.props ?? {}) as unknown as Omit<ComponentProps<typeof Menu>, "onclose">);

  function withActions(items: MenuItem[]): MenuItem[] {
    return items.map((item) => {
      if ("separator" in item) {
        return item;
      }
      return "submenu" in item ? { ...item, submenu: withActions(item.submenu) } : { ...item, action: () => {} };
    });
  }
</script>

<div class="window">
  <Menu {...given} items={withActions(given.items)} onclose={() => {}} />
</div>

<style>
  .window {
    position: absolute;
    inset: 0;
    contain: layout;
  }
</style>
