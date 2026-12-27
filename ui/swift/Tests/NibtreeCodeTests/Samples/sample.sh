#!/usr/bin/env bash
# Sends the orders. größe 日本
set -euo pipefail
export PATH="$HOME/bin:$PATH" LIMIT=10
readonly name='it is \n raw' other=$'a\tb'
count=0; total=$((count + 1)); size=${#name}

function send() {
  local url="${1:-http://localhost}" file=$2
  if [[ -f "$file" && $count -lt 10 ]]; then
    post --silent -X POST "$url/$(basename "$file" .json)" -d @"$file" | grep -q "ok" || return 1
  elif [ ! -d /tmp/orders ]; then
    mkdir -p /tmp/orders && cd /tmp/orders
  else
    echo "nothing: ${file%.*} \"quoted\" \$5 $" >&2
  fi
}

for file in *.json a1 1a 42 7; do
  send "http://host" "$file" & pid=$!
  files+=("$file")
  (( count += 1 ))
done

while read -r line; do
  case "$line" in
    start|stop) echo true ;;
    *) echo false; exit $? ;;
  esac
done < <(find . -name '*.txt' -print0)

now=`date +%s` old=`echo "$now" 'x'`
deep=$(cat $(ls "$(pwd)/a b" | sort -u) (one two) 'c)' )
map=${map:-{a}} braces=${x/"a"/'b'}
list=$$ first=$1 all=$@ long=$10 none=$
echo a\ b \$c -- --long-flag=3 -x <<< "here"
git commit -m "a message
over lines"

cat <<EOF
Dear $name, "quoted" text
EOF not yet
EOF
cat <<-'END' | sed s/a/b/
	Tabs before $it
END
cat << "TWO WORDS"
text
TWO WORDS
until false; do sleep 1; done
unset name; exit 0
echo "never $(ends
  here "or
  not
broken=${a
cat << EOF
  'never ends
