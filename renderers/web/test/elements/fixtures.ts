import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const dir = join(
  dirname(fileURLToPath(import.meta.url)),
  "../../../../design/fixtures/elements",
);

export type ElementCase<T> = { name: string; data: T };

/** Cases from `design/fixtures/elements/<id>.json`. */
export function loadFixture<T>(id: string): ElementCase<T>[] {
  const file = JSON.parse(readFileSync(join(dir, `${id}.json`), "utf8")) as {
    cases: ElementCase<T>[];
  };
  return file.cases;
}
