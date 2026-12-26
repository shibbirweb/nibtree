// Reads what a scene's file holds, field by field.

export type Json = Record<string, unknown>;

/** Reads the fields of one JSON object, and names the scene when one is wrong. */
export class Fields {
  constructor(
    private readonly place: string,
    private readonly data: Json,
    known: string[],
  ) {
    const extra = Object.keys(data).filter((key) => !known.includes(key));
    if (extra.length > 0) {
      this.fail(`does not know ${extra.join(", ")}`);
    }
  }

  fail(problem: string): never {
    throw new Error(`${this.place} ${problem}`);
  }

  text(key: string): string {
    const value = this.data[key];
    return typeof value === "string" ? value : this.fail(`needs a text "${key}"`);
  }

  size(key: string): number {
    const value = this.data[key];
    return typeof value === "number" && Number.isInteger(value) && value > 0
      ? value
      : this.fail(`needs a whole number "${key}"`);
  }

  optionalText(key: string): string | null {
    return this.data[key] === undefined ? null : this.text(key);
  }

  flag(key: string): boolean {
    const value = this.data[key];
    return typeof value === "boolean" ? value : this.fail(`needs true or false for "${key}"`);
  }

  list(key: string): unknown[] {
    const value = this.data[key];
    return Array.isArray(value) ? value : this.fail(`needs a list "${key}"`);
  }

  texts(key: string): string[] {
    return this.list(key).map((text) => (typeof text === "string" ? text : this.fail(`needs only texts in "${key}"`)));
  }

  oneOf<Word extends string>(key: string, words: readonly Word[]): Word {
    const value = this.text(key);
    return words.find((word) => word === value) ?? this.fail(`has no "${key}" called "${value}"`);
  }
}

export function object(value: unknown): Json {
  return value !== null && typeof value === "object" && !Array.isArray(value) ? (value as Json) : {};
}
