import type { MaybeRefOrGetter } from "vue";
import type { VehicleLoadoutTabsEnum } from "@/frontend/components/Vehicles/LoadoutModal/types";
import type { LoadoutModel } from "@/frontend/composables/useLoadoutTarget";
import type { SourceLoadout } from "@/frontend/composables/useSystemLoadouts";
import type { LoadoutDraft } from "@/frontend/stores/loadoutDraft";
import { useComlink } from "@/shared/composables/useComlink";

type EditorOptions = {
  loadoutId?: string;
  draft?: LoadoutDraft;
  basedOn?: SourceLoadout;
  tab?: VehicleLoadoutTabsEnum;
};

// The loadout editor on a ship nobody has to own.
export const useShipLoadoutEditor = (model: MaybeRefOrGetter<LoadoutModel>) => {
  const comlink = useComlink();

  const openEditor = (options: EditorOptions = {}) => {
    comlink.emit("open-modal", {
      component: () =>
        import("@/frontend/components/Vehicles/LoadoutModal/index.vue"),
      large: true,
      props: {
        model: toValue(model),
        editable: true,
        loadoutId: options.loadoutId,
        newLoadout: !options.loadoutId,
        draft: options.draft,
        basedOn: options.basedOn,
        tab: options.tab,
      },
    });
  };

  return { openEditor };
};
