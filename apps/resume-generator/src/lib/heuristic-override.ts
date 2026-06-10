export async function withHeuristicOverride<T>(enabled: boolean, action: () => Promise<T>): Promise<T> {
  const previous = process.env.OFFERLAB_FORCE_HEURISTIC;
  if (enabled) {
    process.env.OFFERLAB_FORCE_HEURISTIC = "1";
  }

  try {
    return await action();
  } finally {
    if (enabled) {
      if (previous === undefined) {
        delete process.env.OFFERLAB_FORCE_HEURISTIC;
      } else {
        process.env.OFFERLAB_FORCE_HEURISTIC = previous;
      }
    }
  }
}
