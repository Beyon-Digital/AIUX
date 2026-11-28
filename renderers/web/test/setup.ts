import "@testing-library/jest-dom/vitest";
import { cleanup } from "@testing-library/react";
import { afterEach } from "vitest";

// globals are off — register DOM cleanup per test explicitly.
afterEach(cleanup);

// jsdom lacks ResizeObserver and popper (tooltip content) measures with it. A
// slow run lets a hovered tooltip open mid-test, which would unmount the tree.
globalThis.ResizeObserver ??= class {
  observe() {}
  unobserve() {}
  disconnect() {}
};
