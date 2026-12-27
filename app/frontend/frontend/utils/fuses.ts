import {
  HardpointCategoryEnum,
  type ComponentRelay,
  type Hardpoint,
} from "@/services/fyApi";

export type FuseSummary = {
  relays: number;
  slots: number;
};

export function summarizeFuses(
  hardpoints: Hardpoint[] | undefined,
): FuseSummary {
  return (hardpoints || []).reduce<FuseSummary>(
    (sum, hardpoint) => {
      const nested = summarizeFuses(hardpoint.hardpoints);
      const slots =
        hardpoint.category === HardpointCategoryEnum.RELAY
          ? (hardpoint.component?.typeData as ComponentRelay | undefined)?.fuses
              ?.slots || 0
          : 0;

      return {
        relays: sum.relays + nested.relays + (slots > 0 ? 1 : 0),
        slots: sum.slots + nested.slots + slots,
      };
    },
    { relays: 0, slots: 0 },
  );
}
