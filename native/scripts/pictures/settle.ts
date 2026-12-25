// Waits until a screen is at rest, so a picture never shows it half loaded and one that never rests is an error.

export interface Settling {
  /** What is still loading, or null. */
  unfinished: () => Promise<string | null>;
  picture: () => Promise<Uint8Array>;
  limitMs: number;
  pauseMs: number;
}

function isSame(left: Uint8Array | null, right: Uint8Array): boolean {
  return left !== null && Buffer.compare(left, right) === 0;
}

/** The picture once nothing loads and two in a row are the same; after `limitMs` an error with the reason. */
export async function pictureAtRest({ unfinished, picture, limitMs, pauseMs }: Settling): Promise<Uint8Array> {
  const end = Date.now() + limitMs;
  let last: Uint8Array | null = null;
  for (;;) {
    let reason = await unfinished();
    if (reason === null) {
      const next = await picture();
      if (isSame(last, next)) {
        return next;
      }
      last = next;
      reason = "the picture still changes";
    } else {
      last = null;
    }
    if (Date.now() > end) {
      throw new Error(`not at rest after ${limitMs / 1000} seconds: ${reason}`);
    }
    await new Promise((done) => setTimeout(done, pauseMs));
  }
}
