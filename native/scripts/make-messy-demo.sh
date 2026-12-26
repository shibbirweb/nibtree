#!/bin/sh
# Builds the messy workspace every part of the native app is tried on, in a few seconds, on macOS and Linux:
#
#   <target>/                      a plain folder, not a repository
#     apps/, libs/, docs/          scripts/make-workspace-demo.sh: everyday changes, a repository in a repository,
#                                  a merge stopped with conflicts (apps/api), a clean one, a plain folder
#     apps/web/plain/one/two/tool  a repository inside apps/web with plain folders between them
#     projekte & ünïcode/atlas – 日本語 🌳 [v2.0]
#                                  the one to work in, neither first nor last: 3000 files, difficult names, long, large,
#                                  empty, binary, image and PDF files, a submodule, a renamed and a deleted file, one
#                                  commit ahead of and one behind its remote, and a repository inside it
#     states/no-commits            no commit yet, one file staged and one not
#     states/detached-head         HEAD on a commit, not on a branch
#     states/a-repository-...      a name of more than 80 characters
#     zz plain folder/             no repository in it
#     .remotes/                    the bare repositories behind atlas and its submodule
#
# Names, dates and contents are the same every time, only the submodule's address depends on the target.
#
# Usage: native/scripts/make-messy-demo.sh <target-dir>

set -eu

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <target-dir>" >&2
  exit 2
fi
target=$1
if [ -e "$target" ] && [ ! -d "$target" ]; then
  echo "Refusing: $target is not a folder" >&2
  exit 1
fi
if [ -d "$target" ] && [ -n "$(ls -A "$target")" ]; then
  echo "Refusing to use a folder that is not empty: $target" >&2
  exit 1
fi
scripts=$(cd "$(dirname "$0")/../../scripts" && pwd -P)
mkdir -p "$target"
target=$(cd "$target" && pwd -P)

# Its own git settings, so the ones of whoever runs this change nothing.
settings=$(mktemp)
trap 'rm -f "$settings"' EXIT
export GIT_CONFIG_GLOBAL="$settings" GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_AUTHOR_DATE='2026-01-15T10:00:00+0000' GIT_COMMITTER_DATE='2026-01-15T10:00:00+0000'
git config --global user.name 'Messy Demo'
git config --global user.email 'messy-demo@example.com'
git config --global init.defaultBranch main
git config --global commit.gpgsign false
git config --global tag.gpgsign false
git config --global core.autocrlf false
git config --global core.hooksPath /dev/null
git config --global advice.detachedHead false
# The submodule's address is a folder, which git refuses otherwise.
git config --global protocol.file.allow always

# The identity is also the repository's own: the app commits here later, without the settings above.
own_settings() {
  git -C "$1" config user.name 'Messy Demo'
  git -C "$1" config user.email 'messy-demo@example.com'
  git -C "$1" config commit.gpgsign false
  git -C "$1" config core.hooksPath /dev/null
}

new_repository() {
  mkdir -p "$1"
  git -C "$1" init -q
  own_settings "$1"
}

commit_all() {
  git -C "$1" add -A
  git -C "$1" commit -q -m "$2"
}

bash "$scripts/make-workspace-demo.sh" "$target" >/dev/null

# A repository in a repository, with plain folders between them.
tool="$target/apps/web/plain/one/two/tool"
new_repository "$tool"
echo 'A plain file between two repositories' >"$target/apps/web/plain/one/between.txt"
echo 'export const TOOL = 1;' >"$tool/tool.ts"
commit_all "$tool" 'Tool: first commit'
echo 'export const TOOL = 2;' >"$tool/tool.ts"

# The bare repositories.
remotes="$target/.remotes"
mkdir -p "$remotes"
git init -q --bare "$remotes/atlas.git"
kit_source="$remotes/kit source"
new_repository "$kit_source"
echo '# Shared kit' >"$kit_source/README.md"
commit_all "$kit_source" 'Kit: first commit'
git clone -q --bare "$kit_source" "$remotes/kit.git"
rm -rf "$kit_source"

# The repository to work in.
atlas="$target/projekte & ünïcode/atlas – 日本語 🌳 [v2.0]"
new_repository "$atlas"
cd "$atlas"

mkdir many
awk 'BEGIN {
  for (number = 1; number <= 3000; number++) {
    folder = int((number - 1) / 100) + 1
    if (number % 100 == 1) { printf "mkdir many/folder-%02d\n", folder }
    printf "echo \"File number %d\" >many/folder-%02d/file-%04d.txt\n", number, folder, number
  }
}' | sh

mkdir -p src docs assets 'with spaces' '[brackets] {and} (more)' '文件夹/子 文件夹' '.hidden folder'
awk 'BEGIN {
  print "// A file of 4000 lines, to scroll and to measure."
  for (number = 2; number <= 4000; number++) { printf "export const value%04d = %d;\n", number, number * 7 }
}' >src/four-thousand-lines.ts
awk 'BEGIN {
  while (size < 1048576) {
    line = sprintf("%08d The quick brown fox jumps over the lazy dog, again and again and again.", ++number)
    print line
    size += length(line) + 1
  }
}' >assets/one-megabyte.txt
: >'empty file.txt'
printf '\000\001\002\003binary\000\377\376\375' >assets/data.bin
{
  printf '\211\120\116\107\015\012\032\012\000\000\000\015\111\110\104\122'
  printf '\000\000\000\001\000\000\000\001\010\002\000\000\000\220\167\123\336'
  printf '\000\000\000\014\111\104\101\124\170\332\143\150\150\150'
  printf '\000\000\003\004\001\201\165\056\001\274\000\000\000\000\111\105\116\104\256\102\140\202'
} >assets/pixel.png

# A PDF of one page, with the places of its parts counted as they are written.
pdf=assets/page.pdf
places=''
pdf_part() {
  places="$places $(($(wc -c <"$pdf")))"
  printf '%s\n' "$1" >>"$pdf"
}
printf '%%PDF-1.4\n' >"$pdf"
pdf_part '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj'
pdf_part '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj'
pdf_part '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200]
/Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj'
pdf_part '4 0 obj << /Length 41 >>
stream
BT /F1 24 Tf 40 90 Td (Messy demo) Tj ET 
endstream
endobj'
pdf_part '5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj'
table=$(($(wc -c <"$pdf")))
{
  printf 'xref\n0 6\n0000000000 65535 f \n'
  for place in $places; do
    printf '%010d 00000 n \n' "$place"
  done
  printf 'trailer << /Size 6 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' "$table"
} >>"$pdf"

long_name=a-file-name-that-is-much-longer-than-any-panel-is-wide-and-has-to-be-cut-somewhere-in-the-middle-or-at-its-end
deep=deep/level-01/level-02/level-03/level-04/level-05/level-06/level-07/level-08/level-09/level-10/level-11/level-12
mkdir -p "$deep"
echo 'Twelve levels down' >"$deep/bottom.txt"
echo 'A long name' >"$deep/$long_name.txt"
echo 'A long name' >"$long_name.md"
echo 'café' >'docs/café naïve über.md'
echo '日本語' >'文件夹/子 文件夹/日本語の名前.txt'
echo 'party' >'🎉 emoji 👩‍👩‍👧 name.txt'
echo 'dots' >'src/many.dots.in.a.name.test.d.ts'
echo 'brackets' >'[brackets] {and} (more)/[id] (copy 1).tsx'
echo 'spaces' >'with spaces/ leading and  double spaces.txt'
echo 'quotes' >"with spaces/it's \"quoted\" & more; \$HOME #1 100%.txt"
echo 'dash' >'-starts-with-a-dash.txt'
echo 'no extension' >LICENSE
echo 'hidden' >'.hidden folder/.hidden file'
echo 'A document that gets a new name, with enough words in it to be known again.' >'docs/old name é.md'
echo 'deleted in the work tree' >docs/deleted.md
echo 'deleted and staged' >docs/deleted-and-staged.md
echo 'becomes a link' >docs/becomes-a-link.md
printf 'one\r\ntwo\r\n' >docs/windows-lines.txt
printf 'no newline at the end' >docs/no-newline.txt
printf 'ignored/\n*.log\n' >.gitignore
git submodule --quiet add "$remotes/kit.git" 'modules/shared kit'
own_settings 'modules/shared kit'
commit_all . 'Atlas: first commit with difficult names: é ü 日本語 🌳'
git tag v1.0
git tag 'release/日本語-2.0'
git branch 'feature/ünïcode-日本語'
git branch "feature/$long_name"

# One commit ahead of the remote and one behind it.
git remote add origin "$remotes/atlas.git"
git commit -q --allow-empty -m 'Only on the remote'
git push -q --set-upstream origin main 'feature/ünïcode-日本語'
git reset -q --soft HEAD~1
git commit -q --allow-empty -m 'Only here'

# Every kind of change.
git mv 'docs/old name é.md' 'docs/new name ü 文件.md'
git rm -q docs/deleted-and-staged.md
rm docs/deleted.md docs/becomes-a-link.md
ln -s no-newline.txt docs/becomes-a-link.md
echo 'export const added = true;' >>src/four-thousand-lines.ts
echo 'staged' >>LICENSE
git add LICENSE
echo 'and not staged' >>LICENSE
echo 'new' >'src/neu ü 新しい 🌱.ts'
mkdir ignored
echo 'ignored' >ignored/output.log
echo 'changed' >>'modules/shared kit/README.md'
git -C 'modules/shared kit' commit -q -a -m 'Kit: a commit its parent does not have'
echo 'changed again' >>'modules/shared kit/README.md'
echo 'new' >'modules/shared kit/untracked.txt'

inner='inner work/a folder/inner repository'
new_repository "$inner"
echo 'inside' >"$inner/inside.txt"
commit_all "$inner" 'Inner: first commit'

# Repositories in other states.
unborn="$target/states/no-commits"
new_repository "$unborn"
echo 'staged' >"$unborn/staged.txt"
git -C "$unborn" add staged.txt
echo 'untracked' >"$unborn/untracked ü.txt"

detached="$target/states/detached-head"
new_repository "$detached"
echo 'one' >"$detached/file.txt"
commit_all "$detached" 'Detached: first commit'
echo 'two' >"$detached/file.txt"
commit_all "$detached" 'Detached: second commit'
git -C "$detached" checkout -q --detach HEAD~1

long_repository="$target/states/a-repository-with-a-name-of-more-than-eighty-characters"
long_repository="$long_repository-that-no-header-or-menu-can-show-in-full"
new_repository "$long_repository"
echo 'long' >"$long_repository/file.txt"
commit_all "$long_repository" 'Long: first commit'

mkdir -p "$target/zz plain folder/ünter ordner"
echo 'no repository here' >"$target/zz plain folder/ünter ordner/notes é.txt"
# Code of a few languages, to look at its colors.
cat >"$target/zz plain folder/order.go" <<'GO'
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
cat >"$target/zz plain folder/Order.java" <<'JAVA'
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
cat >"$target/zz plain folder/order.php" <<'PHP'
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

echo "Created the messy workspace $target"
