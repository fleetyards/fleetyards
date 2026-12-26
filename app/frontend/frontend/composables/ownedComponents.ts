import type { CraftedPart } from "@/frontend/composables/craftedComponent";
import type {
  LoadoutComponentRef,
  LoadoutOption,
  OwnedComponent,
  VehicleLoadoutItemCrafted,
} from "@/services/fyApi";

export const toCraftedPart = (
  crafted: VehicleLoadoutItemCrafted,
): CraftedPart => ({
  blueprintId: crafted.blueprintId,
  blueprintSlug: crafted.blueprintSlug,
  qualities: Object.fromEntries(
    crafted.qualities.map((entry) => [entry.position, entry.quality]),
  ),
});

// Something a slot can be given: a part as catalogued, or one crafted batch of
// it the reader holds, and what they hold of it.
export interface LoadoutCandidate {
  id: string;
  component: LoadoutComponentRef;
  crafted?: CraftedPart;
  owned: OwnedComponent[];
}

/**
 * The parts a slot takes, with what the reader holds of each. A part as
 * catalogued is always one candidate, held or not; each crafted grade held is
 * one more, however many places it lies in.
 */
export const loadoutCandidates = (
  options: LoadoutOption[],
  owned: OwnedComponent[],
  keyOf: (crafted?: CraftedPart) => string | undefined,
): LoadoutCandidate[] =>
  options.flatMap(({ component }) => {
    const plain: LoadoutCandidate = {
      id: component.id,
      component,
      owned: [],
    };
    const byCrafting = new Map<string, LoadoutCandidate>();

    owned
      .filter((lot) => lot.componentId === component.id)
      .forEach((lot) => {
        if (!lot.crafted) {
          plain.owned.push(lot);
          return;
        }

        const crafted = toCraftedPart(lot.crafted);
        const id = `${component.id}:${keyOf(crafted)}`;
        const candidate = byCrafting.get(id) ?? {
          id,
          component,
          crafted,
          owned: [],
        };
        candidate.owned.push(lot);
        byCrafting.set(id, candidate);
      });

    return [plain, ...byCrafting.values()];
  });
