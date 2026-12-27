<script lang="ts">
  import CompletionList from "$ui/components/CompletionList.svelte";
  import Stack from "$ui/components/Stack.svelte";
  import Text from "$ui/components/Text.svelte";
  import type { CompletionItem } from "$ui/logic/completionBadge";

  const items: CompletionItem[] = [
    { label: "return", type: "keyword", ranges: [[0, 2]] },
    { label: "readFile", ranges: [[0, 2]] },
    { label: "removeItem", type: "method", ranges: [[0, 2]] },
    { label: "Request", type: "class", ranges: [[0, 2]] },
    { label: "RETRIES", type: "constant", ranges: [[0, 2]] },
  ];
  const many: CompletionItem[] = Array.from({ length: 40 }, (_, index) => ({ label: `value${index}` }));

  let selected = $state(1);
</script>

<Stack gap="md">
  <CompletionList {items} {selected} onselect={(index) => (selected = index)} />
  <Text tone="dim">More rows than fit</Text>
  <CompletionList items={many} selected={12} label="Many words" />
</Stack>
