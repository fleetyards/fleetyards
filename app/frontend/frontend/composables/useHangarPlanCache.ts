import { useQueryClient } from "@tanstack/vue-query";
import {
  type HangarPlan,
  getHangarPlanQueryKey,
  getHangarPlanResourcesQueryKey,
} from "@/services/fyApi";

type RefreshOptions = { marksOnly?: boolean };

// Every edit answers with the whole plan, so the editor takes it as the new
// state and only refetches what is derived from it: summary, comparison, drift
// and the resources the plan uses up. The list is matched exactly, since its
// key prefixes every plan's own.
//
// A mark on a ship uses up no resource, and the resources are by far the
// slowest and largest of these to load, so an edit of marks alone keeps them.
export const useHangarPlanCache = () => {
  const queryClient = useQueryClient();

  const refreshDerived = (
    planId: string,
    { marksOnly = false }: RefreshOptions = {},
  ) => {
    const resourcesKey = getHangarPlanResourcesQueryKey(planId)[3];

    void queryClient.invalidateQueries({
      predicate: (query) =>
        query.queryKey[0] === "hangar" &&
        query.queryKey[1] === "plans" &&
        query.queryKey[2] === planId &&
        query.queryKey.length > 3 &&
        !(marksOnly && query.queryKey[3] === resourcesKey),
    });
    void queryClient.invalidateQueries({
      queryKey: ["hangar", "plans"],
      exact: true,
    });
  };

  const updatePlan = (plan: HangarPlan, options?: RefreshOptions) => {
    queryClient.setQueryData(getHangarPlanQueryKey(plan.id), plan);
    refreshDerived(plan.id, options);
  };

  return { updatePlan, refreshDerived };
};
