import React from "react";
export function List({ items, onPick }) {
  const [open, setOpen] = React.useState(false);
  return (
    <ul className="list" onClick={() => setOpen(!open)}>
      {items.map((item) => <Item.Row key={item.id} {...item} label="a" />)}
      <>Fish &amp; chips {open ? "yes" : <b>no</b>}</>
    </ul>
  );
}
