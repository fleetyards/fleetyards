import { QueryClient } from "@tanstack/vue-query";
import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  type HangarPlan,
  getHangarPlanComparisonQueryKey,
  getHangarPlanDriftQueryKey,
  getHangarPlanQueryKey,
  getHangarPlanResourcesQueryKey,
  getHangarPlanSummaryQueryKey,
} from "@/services/fyApi";
import { useHangarPlanCache } from "./useHangarPlanCache";

const client = vi.hoisted(() => ({ current: undefined as unknown }));

vi.mock("@tanstack/vue-query", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useQueryClient: () => client.current,
}));

const derived = {
  summary: getHangarPlanSummaryQueryKey("plan"),
  comparison: getHangarPlanComparisonQueryKey("plan"),
  drift: getHangarPlanDriftQueryKey("plan"),
  resources: getHangarPlanResourcesQueryKey("plan"),
};

const plan = { id: "plan", name: "Lean" } as HangarPlan;

describe("useHangarPlanCache", () => {
  let queryClient: QueryClient;

  const refreshed = () =>
    Object.entries(derived)
      .filter(([, key]) => queryClient.getQueryState(key)?.isInvalidated)
      .map(([name]) => name);

  beforeEach(() => {
    queryClient = new QueryClient();
    client.current = queryClient;
    Object.values(derived).forEach((key) =>
      queryClient.setQueryData(key as readonly unknown[], {}),
    );
  });

  it("takes the plan and refreshes all that is derived from it", () => {
    useHangarPlanCache().updatePlan(plan);

    expect(queryClient.getQueryData(getHangarPlanQueryKey("plan"))).toEqual(
      plan,
    );
    expect(refreshed()).toEqual([
      "summary",
      "comparison",
      "drift",
      "resources",
    ]);
  });

  it("keeps the resources when only marks changed", () => {
    useHangarPlanCache().updatePlan(plan, { marksOnly: true });

    expect(refreshed()).toEqual(["summary", "comparison", "drift"]);
  });
});
