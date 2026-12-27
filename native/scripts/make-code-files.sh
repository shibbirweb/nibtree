#!/bin/sh
# Writes files of a few languages into a folder that is there, to look at their colors. The messy demo uses it.
# Usage: make-code-files.sh <folder>
set -eu

folder="$1"

cat >"$folder/order.go" <<'GO'
package orders

import "fmt"

// Order is one order.
type Order struct {
	Name  string `json:"name"`
	Total float64
}

/* Add says
   how many there are. */
func (o *Order) Add(names []string, count int) (int, error) {
	for i, name := range names {
		if i >= 0x1F && name != "" {
			return i, fmt.Errorf("bad %s\n", name)
		}
	}
	return len(names) * count, nil
}
GO
cat >"$folder/Order.java" <<'JAVA'
package orders;

import java.util.List;

/** One order. */
public final class Order<T> extends Base {
    private static final int LIMIT = 0x1F;

    @Override
    public List<T> small(List<T> items, int count) {
        if (items == null || count > LIMIT) {
            throw new Failure("bad\n" + 'x');
        }
        // Only the small ones
        return items.stream().filter(item -> item.size() < 2);
    }
}
JAVA
cat >"$folder/order.php" <<'PHP'
<h1 class="title">Orders &amp; more</h1>
<?php
namespace App\Models;

// One order.
final class Order extends Model
{
    private ?string $name = null;

    public function add(int $count = 1): string
    {
        $this->total += $count * 1.5;
        return "Hello {$this->name}" . 'it\'s';
    }
}
?>
<p><?= $order->name ?></p>
PHP
cat >"$folder/order.rb" <<'RUBY'
require "json"
=begin
A block of comment.
=end
module Orders
  LIMIT = 0x1F
  class Order < Base
    attr_reader :name, :"a name"
    def initialize(name, count: 0, &block)
      @name = name
      $stderr.puts "Order #{name} has #{count + 1}\n"
      @items.each do |item, index|
        next if item.nil? && !item.done?
      end
    end
    def text
      sql = <<~SQL
        SELECT * FROM orders
      SQL
      sql =~ /^[a-z]+(\/)$/i ? :yes : 4.5e-3 / 2
    end
  end
end
words = %w[one two] + %Q{a #{b} c} # comment
RUBY
cat >"$folder/send.sh" <<'SHELL'
#!/usr/bin/env bash
# Sends the orders.
set -euo pipefail
export PATH="$HOME/bin:$PATH" LIMIT=10
count=0; total=$((count + 1)); size=${#name}
function send() {
  local url="${1:-http://host}" file=$2
  if [[ -f "$file" && $count -lt 10 ]]; then
    grep --silent "ok" "$(basename "$file" .json)"
  else
    echo 'nothing' "\"quoted\" \$5" >&2
  fi
}
for file in *.json 42; do
  send "$file" & pid=$!
done
now=`date +%s`
cat <<EOF
Dear $name, "quoted"
EOF
exit 0
SHELL
cat >"$folder/List.tsx" <<'TSX'
interface Props<T> { items: T[]; open: boolean }
export const List = <T,>({ items, open }: Props<T>) => {
  const ref = useRef<HTMLDivElement>(null);
  return (
    <div ref={ref} className="list">
      {items.map((item) => <Item.Row key={item.id} />)}
      <Button kind="primary" disabled onClick={() => pick()}>
        Go &amp; pick {open ? "yes" : <b>no</b>}
      </Button>
      <>{/* a comment */}</>
    </div>
  );
};
TSX
