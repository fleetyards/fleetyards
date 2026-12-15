import {
  useUpdateModel as useUpdateModelMutation,
  getModelsQueryKey,
} from "@/services/fyAdminApi";
import { useQueryClient } from "@tanstack/vue-query";

export const useModelUpdateMutation = () => {
  const queryClient = useQueryClient();

  const modelsQueryKey = computed(() => {
    return getModelsQueryKey();
  });

  const updateMutation = useUpdateModelMutation({
    mutation: {
      onSuccess: (updatedModel) => {
        queryClient.setQueryData(modelsQueryKey.value, (previousModels) => {
          if (!previousModels) {
            return previousModels;
          }

          return {
            ...previousModels,
            items: previousModels.items.map((model) =>
              model.id === updatedModel.id ? updatedModel : model,
            ),
          };
        });
      },
      onSettled: () => {
        void queryClient.invalidateQueries({
          queryKey: modelsQueryKey.value,
        });
      },
    },
  });

  return {
    updateMutation,
  };
};
