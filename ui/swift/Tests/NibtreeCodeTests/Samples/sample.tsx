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
