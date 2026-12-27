# CompletionList

The words an editor offers while you type, each with a badge for its kind and the typed letters marked.

```ts
import CompletionList from "@nibtree/ui/components/CompletionList.svelte";
```

Group: Editor. Also known as: Autocomplete, Suggestions.

## When to use

Use under the caret of an editor that has no list of its own; CodeMirror draws this look itself. The editor keeps the
keyboard and moves `selected`.

## Props

- `items` (`CompletionItem[]`, required): The words, the best first: `{ label, type?, ranges? }`.
- `selected` (`number`, default `0`): The row that Return takes; it scrolls into view.
- `label` (`string`, default `"Completions"`): Accessible name.
- `onselect` (`(index: number) => void`): A row was pressed.

## Example: Under a caret

```svelte
<CompletionList {items} {selected} onselect={accept} />
```

## Logic

- `logic/completionBadge.ts`
- `logic/highlight.ts`
