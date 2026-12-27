/**
 * Which CI jobs a change needs. Each area lists what its jobs read, also outside their own folder: a file that is
 * missing here is a job that does not run. `except` takes files out again.
 */
const PAGE = [/^src\//, /^static\//, /^ui\/web\/(src\/lib\/|package\.json$)/, /^ui\/design-tokens\//];
const APP = [...PAGE, /^src-tauri\//, /^(package\.json|bun\.lock|vite\.config\.js|svelte\.config\.js|tsconfig\.json)$/];
const TESTS_AND_DOCS = [/\.test\.ts$/, /^ui\/web\/src\/lib\/docs\//];
/** The native app's bridge is in no build of the current app. */
const NOT_IN_APP = [/^src-tauri\/native\//, ...TESTS_AND_DOCS];
const WINDOWS_ONLY = /^src-tauri\/tauri\.windows[^/]*\.json$/;
const LINUX_ONLY = /^src-tauri\/tauri\.linux[^/]*\.json$/;
const DEMO_SCRIPTS = /^scripts\/make-[^/]*\.sh$/;
const PLANS = /^docs\/plans\//;

interface Area {
  reads: RegExp[];
  except?: RegExp[];
}

export const AREAS = {
  /** Vitest, svelte-check, Prettier, the version check and the wiki check. */
  frontend: {
    reads: [
      /^(src|static|ui|scripts|npm|docs)\//,
      // The fixtures are written and read by tests of both apps.
      /^native\/(scripts|scenes|Kit\/Tests\/NibtreeKitTests\/Fixtures)\//,
      /^src-tauri\/Cargo\.(toml|lock)$/,
      // Files at the top, such as package.json and CHANGELOG.md.
      /^[^/]+$/,
    ],
    except: [PLANS],
  },
  /** The same on Windows, which checks no words. */
  windowsFrontend: {
    reads: [
      /^(src|static|ui|scripts|npm)\//,
      /^native\/(scripts|scenes|Kit\/Tests\/NibtreeKitTests\/Fixtures)\//,
      /^src-tauri\/Cargo\.toml$/,
      /^[^/]+$/,
    ],
    except: [/\.md$/, /\.swift$/],
  },
  rust: {
    reads: [
      /^src-tauri\//,
      DEMO_SCRIPTS,
      // Read by tests with include_str!.
      /^src\/.*\.cases\.json$/,
      /^native\/Kit\/Sources\/CNibtree\//,
    ],
  },
  /** The Swift UI library beside its ui/web twins. */
  swiftParity: { reads: [/^ui\/(swift|web|design-tokens)\//, /^bun\.lock$/], except: [/^ui\/web\/.*\.test\.ts$/] },
  swiftLibrary: { reads: [/^ui\/swift\//] },
  /** Code colors, compared with what the current app's grammars give. */
  code: {
    reads: [
      /^ui\/swift\/(Package\.swift$|Sources\/NibtreeCode\/|Tests\/NibtreeCodeTests\/|scripts\/code-inks)/,
      /^(src|ui\/web\/src)\/lib\/editor\//,
      /^bun\.lock$/,
    ],
  },
  nativeKit: { reads: [/^native\/(Kit|scripts)\//, /^src-tauri\//, DEMO_SCRIPTS] },
  nativeApp: {
    reads: [
      /^native\//,
      /^ui\/swift\/(Package\.swift$|Sources\/)/,
      /^src-tauri\//,
      /^static\/file-icons\//,
      DEMO_SCRIPTS,
    ],
  },
  scenes: {
    reads: [...PAGE, /^native\/(scenes|scripts)\//, /^scripts\/ui-test\//, DEMO_SCRIPTS],
    except: TESTS_AND_DOCS,
  },
  macosApp: { reads: APP, except: [...NOT_IN_APP, WINDOWS_ONLY, LINUX_ONLY] },
  windowsInstaller: { reads: APP, except: [...NOT_IN_APP, LINUX_ONLY] },
  linuxPackages: {
    reads: [...APP, /^scripts\/(deb-package|debPackage|versioning)\.ts$/],
    except: [...NOT_IN_APP, WINDOWS_ONLY],
  },
  /** The browser version: the npm packages and the Docker image. */
  browser: {
    reads: [
      ...APP,
      /^(npm|docker|scripts\/ui-test)\//,
      /^scripts\/(ui-test|browser-smoke|npm-package|npmPackages|docker-context|docker-tags|dockerImage|tarball)\.ts$/,
      /^scripts\/(version|versioning|release-verify)\.ts$/,
      DEMO_SCRIPTS,
    ],
    except: [/^src-tauri\/native\//, /^ui\/web\/src\/lib\/docs\//, WINDOWS_ONLY, LINUX_ONLY],
  },
} satisfies Record<string, Area>;

export type AreaName = keyof typeof AREAS;

/** What decides which jobs run: a mistake in it must show in a full run. */
const DECIDERS = [/^scripts\/ciAreas\.ts$/, /^scripts\/ci-areas\.ts$/];

/**
 * The areas a change touches. `changedFiles` is null when it is not known, as in a run started by hand or for a
 * release, and `workflowPath` is the workflow that asks: both a change of that and of what decides here need all jobs.
 */
export function touchedAreas(changedFiles: string[] | null, workflowPath: string): Record<AreaName, boolean> {
  const files = changedFiles ?? [];
  const isDecider = (filePath: string): boolean =>
    filePath === workflowPath || DECIDERS.some((decider) => decider.test(filePath));
  const needsAll = changedFiles === null || files.some(isDecider);
  const isTouched = ({ reads, except = [] }: Area): boolean =>
    files.some((filePath) => reads.some((read) => read.test(filePath)) && !except.some((left) => left.test(filePath)));
  return Object.fromEntries(Object.entries(AREAS).map(([name, area]) => [name, needsAll || isTouched(area)])) as Record<
    AreaName,
    boolean
  >;
}
