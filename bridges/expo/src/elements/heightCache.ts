/**
 * The last height measured for an element's content. A list that remounts a row
 * starts from it, instead of from nothing until the native view reports again.
 * It is only a starting value: the next measurement replaces it.
 */
export interface MeasuredSize {
  width: number;
  height: number;
}

export const HEIGHT_CACHE_LIMIT = 500;

// Insertion order is age: the first key is the oldest.
const sizes = new Map<string, MeasuredSize>();

/** Identifies what the native view draws. The data is hashed, not retained. */
export function heightKey(
  element: string,
  propsJson: string,
  themeJson: string | undefined,
): string {
  const theme = themeJson ?? "";
  return `${element}:${theme.length}:${hash(theme)}:${propsJson.length}:${hash(propsJson)}`;
}

/** 32-bit FNV-1a. */
function hash(text: string): number {
  let value = 0x811c9dc5;
  for (let index = 0; index < text.length; index += 1) {
    value = Math.imul(value ^ text.charCodeAt(index), 0x01000193);
  }
  return value >>> 0;
}

export function readHeight(key: string): MeasuredSize | undefined {
  return sizes.get(key);
}

export function writeHeight(key: string, size: MeasuredSize): void {
  sizes.delete(key);
  sizes.set(key, size);
  if (sizes.size > HEIGHT_CACHE_LIMIT) {
    sizes.delete(sizes.keys().next().value as string);
  }
}

export function clearHeightCache(): void {
  sizes.clear();
}
