/**
 * Writes which areas of the repository a pull request or a push changed, as outputs of a workflow step. Jobs run only
 * when their area says "true" (ciAreas.ts). For pull requests the checkout needs `fetch-depth: 2`.
 *
 *     bun scripts/ci-areas.ts .github/workflows/ci.yml
 */
import { execFileSync } from "node:child_process";
import { appendFileSync } from "node:fs";
import { touchedAreas } from "./ciAreas";

const workflowPath = process.argv[2] ?? "";
const eventName = process.env.EVENT ?? "";
const pushedFrom = process.env.BEFORE ?? "";

function git(...args: string[]): string {
  return execFileSync("git", args, { encoding: "utf8" });
}

/** Null when all jobs must run. A moved file counts at both places. */
function changedFiles(): string[] | null {
  let base: string;
  if (eventName === "pull_request") {
    // Checked out as the merge commit, whose first parent is the base branch.
    base = "HEAD^1";
  } else if (eventName === "push" && /^(?!0+$)[0-9a-f]{40}$/.test(pushedFrom)) {
    try {
      // Only in the short checkout of CI: in a whole repository `--depth` would cut its history off.
      if (git("rev-parse", "--is-shallow-repository").trim() === "true") {
        git("fetch", "--quiet", "--no-tags", "--depth=1", "origin", pushedFrom);
      }
      git("cat-file", "-e", `${pushedFrom}^{commit}`);
    } catch {
      return null;
    }
    base = pushedFrom;
  } else {
    return null;
  }
  return git("diff", "--name-only", "--no-renames", "-z", base, "HEAD").split("\0").filter(Boolean);
}

const files = changedFiles();
console.log(files === null ? "Everything runs." : `${files.length} files changed:\n${files.slice(0, 200).join("\n")}`);
const outputs = Object.entries(touchedAreas(files, workflowPath))
  .map(([name, isTouched]) => `${name}=${isTouched}`)
  .join("\n");
console.log(`\n${outputs}`);
if (process.env.GITHUB_OUTPUT) {
  appendFileSync(process.env.GITHUB_OUTPUT, `${outputs}\n`);
}
