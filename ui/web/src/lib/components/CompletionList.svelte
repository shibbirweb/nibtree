<!-- The words an editor offers while you type: a badge for each one's kind, the typed letters in the accent color and
     one row selected. CodeMirror draws the same list itself in the app (editor/panelThemes.ts); an editor of another
     platform draws this one. It never takes the keyboard. -->
<script lang="ts">
  import { highlightParts } from "../logic/highlight";
  import { completionBadge, type CompletionItem } from "../logic/completionBadge";

  interface Props {
    items: CompletionItem[];
    selected?: number;
    label?: string;
    onselect?: (index: number) => void;
  }

  let { items, selected = 0, label = "Completions", onselect }: Props = $props();

  let list: HTMLUListElement | null = $state(null);

  $effect(() => {
    list?.children[selected]?.scrollIntoView?.({ block: "nearest" });
  });

  function pick(event: MouseEvent, index: number): void {
    // The editor keeps the keyboard.
    event.preventDefault();
    onselect?.(index);
  }
</script>

<div class="completions">
  <ul bind:this={list} role="listbox" aria-label={label}>
    {#each items as item, index (index)}
      {@const badge = completionBadge(item.type)}
      <li role="option" tabindex="-1" aria-selected={index === selected} onmousedown={(event) => pick(event, index)}>
        <span
          class="badge"
          style:color={badge ? `var(${badge.token})` : null}
          style:background-color={badge ? `color-mix(in srgb, var(${badge.token}) 18%, transparent)` : null}
          aria-hidden="true">{badge?.letter ?? ""}</span
        >{#each highlightParts(item.label, item.ranges ?? []) as part, place (place)}{#if part.match}<b>{part.text}</b
            >{:else}{part.text}{/if}{/each}
      </li>
    {/each}
  </ul>
</div>

<style>
  .completions {
    width: max-content;
    max-width: min(var(--editor-completion-max-width), 95vw);
    overflow: hidden;
    border: 1px solid var(--border-strong);
    border-radius: var(--editor-completion-radius);
    background: var(--panel);
    box-shadow: var(--shadow);
    color: var(--text);
  }

  ul {
    min-width: var(--editor-completion-min-width);
    max-height: 16em;
    margin: 0;
    padding: var(--editor-completion-list-padding-y) 0;
    overflow: hidden auto;
    font-family: var(--font-mono);
    font-size: var(--code-size);
    list-style: none;
    white-space: nowrap;
  }

  li {
    padding: var(--editor-completion-item-padding-y) var(--editor-completion-item-padding-right)
      var(--editor-completion-item-padding-y) var(--editor-completion-item-padding-left);
    overflow-x: hidden;
    line-height: 1.6;
    text-overflow: ellipsis;
    cursor: pointer;
  }

  li[aria-selected="true"] {
    background: var(--selected);
  }

  b {
    color: var(--accent);
    font-weight: 600;
  }

  .badge {
    display: inline-block;
    box-sizing: content-box;
    width: 1.35em;
    height: 1.35em;
    margin-right: 0.6em;
    border-radius: 50%;
    font-family: var(--font-ui);
    font-size: 72%;
    font-weight: 600;
    line-height: 1.35em;
    text-align: center;
    vertical-align: middle;
  }
</style>
