// Every scenario of the Swift library, and what is wrong with them before anything is drawn: a prop or a value that no
// scenario tries, or that the Swift harness does not read. It needs no Mac, so a test runs it too.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { componentDocs } from "../../../web/src/lib/docs";
import { swiftComponents } from "../coverage";
import { propProblems, stateProblems, swiftProps } from "./props";
import { scenarioProblems, type Scenario } from "./scenario";
import { harnessSource } from "./swiftBinary";

export function checkedScenarios(swiftRoot: string): { scenarios: Scenario[]; problems: string[] } {
  const scenarioDir = join(swiftRoot, "parity");
  const codeLanguages = join(swiftRoot, "Sources/NibtreeCode/NCodeLanguage.swift");
  const known = new Set(swiftComponents());
  const seen = new Set<string>();
  const problems: string[] = [];
  const scenarios: Scenario[] = [];
  // By name: Linux gives them in any order.
  const files = readdirSync(scenarioDir).filter((name) => name.endsWith(".json"));
  for (const file of files.sort()) {
    const content: unknown = JSON.parse(readFileSync(join(scenarioDir, file), "utf8"));
    problems.push(...scenarioProblems(file, content, known, seen));
    scenarios.push(...(content as Scenario[]));
  }
  const harness = harnessSource(swiftRoot);
  for (const component of known) {
    const own = readFileSync(join(swiftRoot, `Sources/NibtreeUI/Components/N${component}.swift`), "utf8");
    // The editor's languages stand in a target of their own, and still need a scenario each.
    const source = component === "CodeEditor" ? own + readFileSync(codeLanguages, "utf8") : own;
    problems.push(...propProblems(component, swiftProps(source, component), scenarios, harness));
    const states = componentDocs.find((doc) => doc.name === component)?.states ?? [];
    problems.push(...stateProblems(component, states, scenarios));
  }
  return { scenarios, problems };
}
