interface Props<T> { items: T[]; render(item: T): JSX.Element }
export const List = <T,>({ items, render }: Props<T>) => {
  const ref = useRef<HTMLDivElement>(null);
  return (
    <div ref={ref} className="list">
      {items.map(render)}
      <Button kind="primary" disabled onClick={(event) => pick(event as Event)}>Go</Button>
    </div>
  );
};
const pick = <T extends Item>(item: T): T | null => (item.size < 3 ? item : null);
type Render = <T>(item: T) => JSX.Element;
const icon = (
  <svg:g xlink:href='#a' data-count={1 + 2} {...rest} aria-label="größe" // why
    /* and how */ hidden>
    a &gt; b, "quoted" 'text' // no comment 日本 {/* a comment */}
    {" "}{open && <Row.Cell a="1" />}{list as Item[]}
  </svg:g>
);
