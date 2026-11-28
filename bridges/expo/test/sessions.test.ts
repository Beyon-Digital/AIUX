import { beforeEach, describe, expect, it, vi } from "vitest";

const native = {
  createSession: vi.fn((_sessionId: string, _configJson: string) =>
    Promise.resolve(),
  ),
  dispatchBatch: vi.fn((_sessionId: string, _eventsJson: string) =>
    Promise.resolve({ applied: 1 }),
  ),
  snapshot: vi.fn(() => Promise.resolve("{}")),
};

vi.mock("../src/AIUXNative", () => ({ getNativeModule: () => native }));

const { createAIUXSession } = await import("../src/sessions");

describe("createAIUXSession", () => {
  beforeEach(() => {
    native.createSession.mockClear();
    native.dispatchBatch.mockClear();
  });

  it("configures the session with protocol 0.2", async () => {
    await createAIUXSession({ sessionId: "s1" });
    const [sessionId, configJson] = native.createSession.mock.calls[0]!;
    expect(sessionId).toBe("s1");
    expect(JSON.parse(configJson)).toEqual({
      protocolVersion: "0.2",
      sessionId: "s1",
    });
    expect(native.dispatchBatch).not.toHaveBeenCalled();
  });

  it("stamps protocol 0.2 on the bootstrap seed", async () => {
    await createAIUXSession({ sessionId: "s2", title: "Demo" });
    const [seed] = JSON.parse(native.dispatchBatch.mock.calls[0]![1]) as {
      type: string;
      sequence: number;
      payload: { protocolVersion: string; session: { title: string } };
    }[];
    expect(seed).toMatchObject({ type: "session.created", sequence: 0 });
    expect(seed!.payload.protocolVersion).toBe("0.2");
    expect(seed!.payload.session.title).toBe("Demo");
  });
});
