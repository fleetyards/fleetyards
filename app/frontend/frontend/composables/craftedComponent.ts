import {
  amountAt,
  byStat,
  isAdditive,
  segmentsOf,
  valueAt,
} from "@/frontend/composables/useQualityRamp";
import {
  EquipmentFireModeKindEnum,
  type BlueprintCostSlot,
  type Component,
  type Equipment,
  type EquipmentFireMode,
  type LoadoutComponentRef,
} from "@/services/fyApi";

/**
 * The part figure each crafted stat scales, by the stat's property key.
 * Mirrors `BlueprintStatBases::COMPONENT` on the server, which resolves the
 * blueprint page's base values from the same fields; a key with no figure in
 * the catalogue -- component health, quantum fuel burn -- moves nothing here.
 */
export const CRAFTED_COMPONENT_FIELDS: Record<string, string> = {
  gpp_itemresource_coolantgeneration: "coolingRate",
  gpp_itemresource_powergeneration: "powerBase",
  gpp_shield_maxhealth: "maxHealth",
  gpp_radar_minaimassistdistance: "aimAssistMin",
  gpp_radar_maxaimassistdistance: "aimAssistRange",
  gpp_quantum_speed: "driveSpeed",
  gpp_weapon_tractor_force: "maxForce",
  gpp_weapon_tractor_maxdist: "maxDistance",
  gpp_weapon_tractor_maxvolume: "maxVolume",
};

// A weapon's damage is split across the types it deals; the factor applies to
// each of them alike.
const WEAPON_DAMAGE = "gpp_weapon_damage";

export type CraftedQualities = Record<number, number>;

// How a part was crafted: the recipe, and the material quality in each of its
// slots by position. A slot left out was filled at the neutral grade.
export interface CraftedPart {
  blueprintId: string;
  blueprintSlug: string;
  qualities: CraftedQualities;
}

export type CraftedChange = { additive: boolean; value: number };

export type CraftedChanges = Map<string, CraftedChange>;

/**
 * What every stat ends up at for the qualities chosen, by property key: a
 * factor, or for an additive stat -- a power plant's pips -- an amount added.
 *
 * Two slots moving one stat are independent factors on it and so multiply, as
 * the blueprint page composes them; amounts add up.
 */
export const craftedFactors = (
  slots: BlueprintCostSlot[],
  qualityFor: (position: number) => number,
) => {
  const changes = new Map<string, CraftedChange>();

  slots.forEach((slot) => {
    byStat(slot.modifiers || []).forEach((group, key) => {
      const segments = segmentsOf(group);
      if (!segments.length) return;

      const at = qualityFor(slot.position);
      const additive = isAdditive(group);
      const held = changes.get(key)?.value;

      changes.set(key, {
        additive,
        value: additive
          ? (held ?? 0) + amountAt(segments, at)
          : (held ?? 1) * valueAt(segments, at),
      });
    });
  });

  return changes;
};

const changed = (value: unknown, change: CraftedChange) => {
  if (typeof value !== "number") return value;

  return change.additive ? value + change.value : value * change.value;
};

// A part's own figures as the changes leave them. Everything the changes do
// not name is the catalogue's.
const craftedTypeData = (
  typeData: Record<string, unknown>,
  changes: CraftedChanges,
) => {
  const crafted: Record<string, unknown> = { ...typeData };

  changes.forEach((change, key) => {
    if (key === WEAPON_DAMAGE) {
      const perShot = crafted.damagePerShot;
      if (perShot && typeof perShot === "object") {
        crafted.damagePerShot = Object.fromEntries(
          Object.entries(perShot).map(([type, value]) => [
            type,
            changed(value, change),
          ]),
        );
      }
      return;
    }

    const field = CRAFTED_COMPONENT_FIELDS[key];
    if (field && field in crafted) {
      crafted[field] = changed(crafted[field], change);
    }
  });

  return crafted;
};

/**
 * The part as crafted: its figures moved by the recipe's factors at the
 * qualities chosen. The catalogue's figure is the neutral grade's, so a part
 * crafted at 500 in every slot reads exactly as the catalogue's.
 */
export const craftedComponent = (
  component: LoadoutComponentRef,
  slots: BlueprintCostSlot[],
  qualityFor: (position: number) => number,
): LoadoutComponentRef => {
  if (!component.typeData) return component;

  return {
    ...component,
    typeData: craftedTypeData(
      component.typeData as Record<string, unknown>,
      craftedFactors(slots, qualityFor),
    ) as LoadoutComponentRef["typeData"],
  };
};

// How much damage a part takes before it fails, kept with its durability
// rather than with its type's own figures.
const INTEGRITY = "gpp_health_maxhealth";

/**
 * A catalogue component as crafted -- its integrity included, which a loadout
 * socket's slimmer record does not carry.
 */
export const craftedCatalogueComponent = (
  component: Component,
  changes: CraftedChanges,
): Component => {
  const integrity = changes.get(INTEGRITY);
  const durability =
    integrity && component.durability
      ? {
          ...component.durability,
          health: changed(component.durability.health, integrity) as
            | number
            | undefined,
        }
      : component.durability;

  return {
    ...component,
    typeData: craftedTypeData(
      (component.typeData ?? {}) as Record<string, unknown>,
      changes,
    ) as Component["typeData"],
    durability,
  };
};

// The equipment figures a recipe moves, as `BlueprintStatBases::EQUIPMENT`
// pairs them on the server. A weapon's DPS follows both its damage and its
// rate of fire, so it moves with either.
const CRAFTED_EQUIPMENT_FIELDS: Record<string, (keyof Equipment)[]> = {
  gpp_armor_damagemitigation: ["damageReduction"],
  gpp_weapon_firerate: ["rateOfFire", "dps"],
  gpp_weapon_damage: ["alphaDamage", "dps"],
  gpp_armor_radiationdissipation: ["radiationScrubRate"],
};

// Armour states its band as one string -- "-75 / 98 °C" -- and some leave the
// degree sign off; the pattern `BlueprintStatBases` reads it with.
const TEMPERATURE = /^\s*(-?[\d.]+)\s*\/\s*(-?[\d.]+)\s*°?\s*C\s*$/;
const TEMPERATURE_KEY = "gpp_armor_temperature";

const roundedDegrees = (value: number) => Math.round(value * 10) / 10;

const craftedTemperature = (
  rating: string | null | undefined,
  changes: CraftedChanges,
) => {
  const match = rating?.match(TEMPERATURE);
  if (!match) return rating;

  let min = Number(match[1]);
  let max = Number(match[2]);
  let moved = false;

  changes.forEach((change, key) => {
    if (!key.startsWith(TEMPERATURE_KEY)) return;

    moved = true;
    if (key.endsWith("min")) {
      min = changed(min, change) as number;
    } else {
      max = changed(max, change) as number;
    }
  });

  return moved ? `${roundedDegrees(min)} / ${roundedDegrees(max)} °C` : rating;
};

const factor = (changes: CraftedChanges, key: string) => {
  const change = changes.get(key);

  return change && !change.additive ? change.value : 1;
};

// How long one cycle of a mode takes at a fire rate, where the cycle is not
// simply the time between shots: a burst waits out its cooldown, a charged
// shot its charge.
const cycleTime = (mode: EquipmentFireMode, fireRate: number) => {
  const shot = 60 / fireRate;

  if (mode.kind === EquipmentFireModeKindEnum.BURST) {
    return (mode.shots ?? 1) * shot + (mode.cooldown ?? 0);
  }
  if (mode.kind === EquipmentFireModeKindEnum.CHARGED) {
    return (
      (mode.charge?.time ?? 0) + Math.max(mode.charge?.cooldown ?? 0, shot)
    );
  }

  return shot;
};

// A fire mode as crafted. Damage scales every shot; fire rate shortens the
// cycle, which for a burst or a charged shot is only part of it. How long it
// fires before overheating changes with the rate too, and is not worked out
// again here, so it is left out rather than shown at the stock figure.
const craftedFireMode = (
  mode: EquipmentFireMode,
  damage: number,
  rate: number,
): EquipmentFireMode => {
  const scaled = (value?: number) =>
    value === undefined ? undefined : value * damage;

  if (mode.kind === EquipmentFireModeKindEnum.BEAM) {
    const damagePerSecond = mode.damagePerSecond
      ? Object.fromEntries(
          Object.entries(mode.damagePerSecond).map(([type, value]) => [
            type,
            scaled(value),
          ]),
        )
      : mode.damagePerSecond;

    return { ...mode, damagePerSecond, dps: scaled(mode.dps) };
  }

  const fireRate = mode.fireRate ? mode.fireRate * rate : mode.fireRate;
  const quicker =
    mode.fireRate && fireRate
      ? cycleTime(mode, mode.fireRate) / cycleTime(mode, fireRate)
      : 1;
  const uncharged = mode.charge?.uncharged;
  const crafted: EquipmentFireMode = {
    ...mode,
    fireRate,
    alpha: scaled(mode.alpha),
    dps: mode.dps === undefined ? undefined : mode.dps * damage * quicker,
    charge: mode.charge && {
      ...mode.charge,
      uncharged: uncharged && {
        ...uncharged,
        alpha: scaled(uncharged.alpha),
        dps:
          uncharged.dps === undefined
            ? undefined
            : uncharged.dps * damage * rate,
      },
    },
  };

  if (rate === 1) return crafted;

  const { timeToOverheat: _time, shotsToOverheat: _shots, ...rest } = crafted;

  return rest;
};

const highest = (values: (number | null | undefined)[]) => {
  const present = values.filter((value): value is number => value != null);

  return present.length ? Math.max(...present) : undefined;
};

/** A piece of equipment as crafted, its temperature band included. */
export const craftedEquipment = (
  equipment: Equipment,
  changes: CraftedChanges,
): Equipment => {
  const crafted = { ...equipment } as unknown as Record<string, unknown>;

  changes.forEach((change, key) => {
    (CRAFTED_EQUIPMENT_FIELDS[key] || []).forEach((field) => {
      crafted[field] = changed(crafted[field], change);
    });
  });

  crafted.temperatureRating = craftedTemperature(
    equipment.temperatureRating,
    changes,
  );

  // Where the modes are known, the headline figures are the best crafted
  // mode's, so the card and the per-mode figures below it agree.
  const modes = equipment.stats?.fireModes;
  if (modes?.length) {
    const damage = factor(changes, "gpp_weapon_damage");
    const rate = factor(changes, "gpp_weapon_firerate");
    const fireModes = modes.map((mode) => craftedFireMode(mode, damage, rate));

    crafted.stats = { ...equipment.stats, fireModes };
    crafted.alphaDamage =
      highest(fireModes.map((mode) => mode.alpha)) ?? crafted.alphaDamage;
    crafted.dps =
      highest(
        fireModes.flatMap((mode) => [mode.dps, mode.charge?.uncharged?.dps]),
      ) ?? crafted.dps;
  }

  return crafted as unknown as Equipment;
};
