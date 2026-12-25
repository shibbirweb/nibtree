// Which pictures belong together: `<scene>-<theme>.png` in the folder of each app.
import { type Scene, type Theme, THEMES } from "./scenes";

export interface PicturePair {
  scene: Scene;
  theme: Theme;
  fileName: string;
}

export function pictureName(scene: Scene, theme: Theme): string {
  return `${scene.name}-${theme}.png`;
}

/** A pair for each scene and theme. A picture that is not there, or that no scene asked for, is an error. */
export function pairPictures(scenes: Scene[], nativeFiles: string[], webFiles: string[]): PicturePair[] {
  const pairs = scenes.flatMap((scene) =>
    THEMES.map((theme) => ({ scene, theme, fileName: pictureName(scene, theme) })),
  );
  const wanted = new Set(pairs.map((pair) => pair.fileName));
  const problems = [
    { app: "native", files: nativeFiles },
    { app: "current", files: webFiles },
  ].flatMap(({ app, files }) => [
    ...[...wanted].filter((file) => !files.includes(file)).map((file) => `the ${app} app has no ${file}`),
    ...files
      .filter((file) => file.endsWith(".png") && !wanted.has(file))
      .map((file) => `no scene asks for ${file} of the ${app} app`),
  ]);
  if (problems.length > 0) {
    throw new Error(`The pictures do not pair up: ${problems.join("; ")}`);
  }
  return pairs;
}
