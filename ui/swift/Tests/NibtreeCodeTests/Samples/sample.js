// Counts things
import fs, { readFile as read } from "node:fs";
export default class Counter extends Base {
  total = 0;
  static #count = 1n;
  set value(next) { this.total = next; }
  async add(amount = 1, ...rest) {
    this.total += amount;
    return await `now ${this.total + 1}`;
  }
}
const { a, b: [c], ...others } = require('x');
var regexp = /a\/[/]b/g, half = a / b / 2;
let done = async (x) => { switch (x) { case 1: break; default: return void 0; } };
function* make() { yield* other(); }
for (const key in others) { if (!(key in a)) { debugger; } }
new Counter().add?.(1)?.then(({ data }) => data, function named() {});
label: while (true) { break label; }
a ||= b && c !== null ? new.target : import.meta.url;
/* block */ console.log("it's", 'a\'b', 0xff, 1_000, .5e-1, NaN);
const broken = [1, (2];
/* never ends
