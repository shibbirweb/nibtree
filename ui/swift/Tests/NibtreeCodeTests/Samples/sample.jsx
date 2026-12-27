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
const empty = <></>, small = a < b && c > d;
const deep = <a b={{ c: `x${<i>y</i>}z` }}><b.c.d /></a>;
function* rows() { yield <li key="1">one</li>; }
const never = <div className="a">{open
