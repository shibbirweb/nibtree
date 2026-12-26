// Starts nibtree-browser on a folder, for the UI tests (workspace.ts) and the screen pictures (native/scripts).

import { spawn, type ChildProcess } from "node:child_process";

export interface Options {
  /** The nibtree-browser program. */
  binary: string;
  /** The built page (bun run build). */
  assets: string;
}

export const TOKEN = "ui-test";

export interface BrowserServer {
  process: ChildProcess;
  /** The address of the page, with the token. */
  url: Promise<string>;
}

/** Serves `folderPath` on a free port, with the home folder and git settings of `env`. */
export function startBrowserServer(options: Options, folderPath: string, env: NodeJS.ProcessEnv): BrowserServer {
  const args = [folderPath, "--no-open", "--port", "0", "--token", TOKEN, "--assets", options.assets];
  const server = spawn(options.binary, args, { env, stdio: ["ignore", "pipe", "pipe"] });
  const url = new Promise<string>((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("nibtree-browser did not start")), 30_000);
    let output = "";
    server.stdout!.on("data", (chunk: Buffer) => {
      output += chunk.toString();
      const match = /running at (\S+)/.exec(output);
      if (match) {
        clearTimeout(timer);
        resolve(match[1]);
      }
    });
    server.on("exit", (code) => reject(new Error(`nibtree-browser exited with ${code}: ${output}`)));
  });
  return { process: server, url };
}
