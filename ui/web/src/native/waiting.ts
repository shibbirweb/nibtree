/** Resolves once nothing under `root` is marked `data-waiting`: an adapter sets it while its component still loads. */
export async function nothingWaiting(root: ParentNode): Promise<void> {
  while (root.querySelector("[data-waiting]")) {
    await new Promise((done) => requestAnimationFrame(done));
  }
}
