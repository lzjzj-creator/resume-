import { describe, expect, it } from "vitest";
import { withHeuristicOverride } from "./heuristic-override";

describe("withHeuristicOverride", () => {
  it("sets and restores the heuristic override when enabled", async () => {
    delete process.env.OFFERLAB_FORCE_HEURISTIC;

    const value = await withHeuristicOverride(true, async () => {
      expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBe("1");
      return "ok";
    });

    expect(value).toBe("ok");
    expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBeUndefined();
  });

  it("preserves an existing value", async () => {
    process.env.OFFERLAB_FORCE_HEURISTIC = "existing";

    await withHeuristicOverride(true, async () => {
      expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBe("1");
    });

    expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBe("existing");
    delete process.env.OFFERLAB_FORCE_HEURISTIC;
  });

  it("does not modify the environment when disabled", async () => {
    delete process.env.OFFERLAB_FORCE_HEURISTIC;

    await withHeuristicOverride(false, async () => {
      expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBeUndefined();
    });

    expect(process.env.OFFERLAB_FORCE_HEURISTIC).toBeUndefined();
  });
});
