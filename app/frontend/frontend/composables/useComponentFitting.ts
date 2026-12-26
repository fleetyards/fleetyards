import type {
  LoadoutSocketGroup,
  LoadoutSocketSlot,
} from "@/frontend/components/Loadout/Socket/types";
import type {
  LoadoutPickerFacet,
  LoadoutPickerOption,
  LoadoutPickerSort,
} from "@/frontend/components/Loadout/Picker/types";
import type { CompareDeltaTone } from "@/frontend/components/Compare/delta";
import {
  type HardpointStat,
  useHardpointStatsFor,
} from "@/frontend/composables/useHardpointStats";
import { useI18n } from "@/shared/composables/useI18n";
import { figureDelta } from "@/frontend/composables/figureDelta";
import {
  type CraftedPart,
  craftedComponent,
} from "@/frontend/composables/craftedComponent";
import {
  toCraftedPart,
  type LoadoutCandidate,
} from "@/frontend/composables/ownedComponents";
import { craftedGrades } from "@/frontend/components/Logistics/crafted";
import { NEUTRAL_QUALITY } from "@/frontend/composables/useQualityRamp";
import {
  type BlueprintCostSlot,
  type Component,
  type Hardpoint,
  type ModelModule,
  HardpointCategoryEnum,
  type LoadoutComponentRef,
  type LoadoutOption,
  type LoadoutSlot,
  type OwnedComponent,
  type VehicleLoadoutItem,
  VehicleLoadoutItemTypeEnum,
} from "@/services/fyApi";

export interface ComponentTab {
  id: string;
  // The hull slots the tab lists, by category; everything below them follows.
  categories: HardpointCategoryEnum[];
}

export const COMPONENT_TABS: ComponentTab[] = [
  { id: "radar", categories: [HardpointCategoryEnum.RADAR] },
  { id: "coolers", categories: [HardpointCategoryEnum.COOLER] },
  { id: "lifeSupport", categories: [HardpointCategoryEnum.LIFESUPPORT] },
  { id: "powerPlants", categories: [HardpointCategoryEnum.POWERPLANT] },
  { id: "shields", categories: [HardpointCategoryEnum.SHIELDGENERATOR] },
  { id: "quantumDrives", categories: [HardpointCategoryEnum.QUANTUMDRIVE] },
  { id: "flightBlades", categories: [HardpointCategoryEnum.CONTROLLER] },
  {
    id: "missiles",
    categories: [
      HardpointCategoryEnum.MISSILE_RACKS,
      HardpointCategoryEnum.MISSILES,
      HardpointCategoryEnum.BOMBS,
    ],
  },
  {
    id: "weapons",
    categories: [
      HardpointCategoryEnum.WEAPONS,
      HardpointCategoryEnum.WEAPON_MOUNTS,
      HardpointCategoryEnum.TURRET,
      HardpointCategoryEnum.MINING_LASERS,
    ],
  },
  {
    id: "auxiliary",
    categories: [
      HardpointCategoryEnum.TRACTOR_BEAMS,
      HardpointCategoryEnum.ORE_PODS,
    ],
  },
];

const CARRIER_CATEGORIES = new Set<string>([
  HardpointCategoryEnum.TURRET,
  HardpointCategoryEnum.WEAPON_MOUNTS,
  HardpointCategoryEnum.WEAPONS,
]);

const ARMED_TYPES = new Set(["WeaponGun", "Missile", "Bomb"]);

const AUXILIARY_TYPES = new Set(["TractorBeam", "TowingBeam"]);

type CarriedPart = Pick<LoadoutComponentRef, "type" | "scKey">;

// The game files type several SureGrip and ViseLock tractor beams as
// SalvageHead; only the `salvage_head_*` items are heads.
const filedType = (part: CarriedPart): string | undefined =>
  part.type === "SalvageHead" && !part.scKey?.startsWith("salvage_head")
    ? "TractorBeam"
    : part.type;

// A turret or mount is filed by the parts it carries, as the ship page files
// it: one holding a tractor beam and no gun, missile or bomb is auxiliary.
// What a locked hull part no tab lists is filed under by the part it holds: a
// mining arm by its head, a tractor arm by its beam, a bomb bay by its bombs.
const HELD_CATEGORIES: Record<string, HardpointCategoryEnum> = {
  WeaponMining: HardpointCategoryEnum.MINING_LASERS,
  TractorBeam: HardpointCategoryEnum.TRACTOR_BEAMS,
  TowingBeam: HardpointCategoryEnum.TRACTOR_BEAMS,
  Bomb: HardpointCategoryEnum.BOMBS,
  Missile: HardpointCategoryEnum.MISSILES,
  WeaponGun: HardpointCategoryEnum.WEAPONS,
};

const categoryCarrying = (
  category: LoadoutSlot["category"],
  carried: CarriedPart[],
) => {
  if (
    category &&
    category !== HardpointCategoryEnum.MODULE &&
    !componentTabOf(category)
  ) {
    const held = carried
      .map(filedType)
      .find((type) => type && HELD_CATEGORIES[type]);

    return held ? HELD_CATEGORIES[held] : category;
  }

  if (!category || !CARRIER_CATEGORIES.has(category)) return category;

  const types = carried.map(filedType);

  return types.some((type) => type && AUXILIARY_TYPES.has(type)) &&
    !types.some((type) => type && ARMED_TYPES.has(type))
    ? HardpointCategoryEnum.TRACTOR_BEAMS
    : category;
};

const loadoutParts = (slots: LoadoutSlot[]): CarriedPart[] =>
  slots.flatMap((slot) => {
    const part = slot.emptied ? undefined : (slot.fitted ?? slot.stock);

    return part ? [part, ...loadoutParts(slot.slots)] : [];
  });

// A saved loadout's slot, by what the loadout fits below it.
export const filedCategory = (slot: LoadoutSlot) =>
  categoryCarrying(slot.category, loadoutParts(slot.slots));

const fittedParts = (entries: FittedSlot[]): CarriedPart[] =>
  entries.flatMap((entry) =>
    entry.content ? [entry.content, ...fittedParts(entry.children)] : [],
  );

// A slot of the fitting, by what it carries now.
export const fittedCategory = (entry: FittedSlot) =>
  categoryCarrying(entry.slot.category, fittedParts(entry.children));

const GUN_PORT_CATEGORIES = new Set<string | undefined>([
  HardpointCategoryEnum.WEAPONS,
  HardpointCategoryEnum.WEAPON_MOUNTS,
]);

// A gun port takes a gimbal or a bare gun, and only what sits in it tells
// whether it is a gun or carries one.
const gunPortCategory = ({ slot, content }: FittedSlot) => {
  if (!GUN_PORT_CATEGORIES.has(slot.category)) return undefined;
  if (content?.category === HardpointCategoryEnum.WEAPON_MOUNTS)
    return HardpointCategoryEnum.WEAPON_MOUNTS;

  return content?.type === "WeaponGun"
    ? HardpointCategoryEnum.WEAPONS
    : undefined;
};

export const componentTabOf = (category?: string) =>
  COMPONENT_TABS.find((tab) =>
    tab.categories.includes(category as HardpointCategoryEnum),
  );

// A slot of the fitting as it stands in the form: the slot, what sits in it,
// and the slots that part brings.
export interface FittedSlot {
  path: string;
  slot: LoadoutSlot;
  content?: LoadoutComponentRef;
  // The recipe the part was crafted from, and the quality per recipe slot;
  // `content` already carries the crafted figures once the recipe is known.
  crafted?: CraftedPart;
  children: FittedSlot[];
}

// A slot whose stock part the loadout took out, in a fitting keyed by path.
export const EMPTIED = "";

type ItemValue = Pick<
  VehicleLoadoutItem,
  "slotPath" | "itemType" | "itemId" | "crafted"
>;

// The ship as the game files deliver it: the modules it comes with, by the slot
// each sits in. Every other slot keeps its stock part by default.
export const stockModules = (modules: ModelModule[]) =>
  modules.filter((mod) => mod.stock);

export const stockModuleValues = (modules: ModelModule[]) =>
  Object.fromEntries(
    stockModules(modules).flatMap((mod) =>
      mod.slot ? [[mod.slot, mod.id]] : [],
    ),
  );

// A saved loadout's items as a fitting holds them, by slot path: the modules,
// the parts in component slots, an emptied one holding EMPTIED, and how each
// crafted part was crafted.
export const loadoutValues = (items: ItemValue[] = []) => {
  const of = (type: VehicleLoadoutItemTypeEnum) =>
    items.filter((item) => item.itemType === type);
  const byPath = (list: ItemValue[], value: (item: ItemValue) => string) =>
    Object.fromEntries(list.map((item) => [item.slotPath, value(item)]));

  return {
    modules: byPath(
      of(VehicleLoadoutItemTypeEnum.MODEL_MODULE),
      (item) => item.itemId ?? EMPTIED,
    ),
    components: {
      ...byPath(
        of(VehicleLoadoutItemTypeEnum.COMPONENT),
        (item) => item.itemId ?? EMPTIED,
      ),
      ...byPath(of(VehicleLoadoutItemTypeEnum.EMPTY), () => EMPTIED),
    },
    crafted: Object.fromEntries(
      items.flatMap((item): [string, CraftedPart][] =>
        item.crafted ? [[item.slotPath, toCraftedPart(item.crafted)]] : [],
      ),
    ),
  };
};

// Two craftings alike: the same recipe, and the same quality in every slot,
// a slot left out reading as the neutral grade it was filled at.
export const craftingKey = (crafted?: CraftedPart) =>
  crafted
    ? JSON.stringify([
        crafted.blueprintId,
        Object.entries(crafted.qualities)
          .filter(([, quality]) => quality !== NEUTRAL_QUALITY)
          .sort(([a], [b]) => Number(a) - Number(b)),
      ])
    : undefined;

// Marks a stacked row's id, which is otherwise its first slot's path.
export const GROUP_SUFFIX = "#stack";

// The kinds of part a loadout fits. A port for anything else -- a cargo rack,
// a battery, a door -- is the shipwright's, and only shows where a part a
// loadout fits sits below it.
const FITTED_TYPES = new Set([
  "WeaponGun",
  "WeaponMining",
  "Turret",
  "TurretBase",
  "UtilityTurret",
  "MissileLauncher",
  "BombLauncher",
  "Missile",
  "Bomb",
  "Shield",
  "PowerPlant",
  "Cooler",
  "QuantumDrive",
  "JumpDrive",
  "Radar",
  "LifeSupportGenerator",
  "FlightController",
  "Module",
  "EMP",
  "QuantumInterdictionGenerator",
  "TractorBeam",
]);

const FITTED_CATEGORIES = new Set<string>([
  HardpointCategoryEnum.RADAR,
  HardpointCategoryEnum.COOLER,
  HardpointCategoryEnum.LIFESUPPORT,
  HardpointCategoryEnum.POWERPLANT,
  HardpointCategoryEnum.SHIELDGENERATOR,
  HardpointCategoryEnum.QUANTUMDRIVE,
  HardpointCategoryEnum.JUMPDRIVE,
  HardpointCategoryEnum.CONTROLLER,
  HardpointCategoryEnum.WEAPONS,
  HardpointCategoryEnum.WEAPON_MOUNTS,
  HardpointCategoryEnum.TURRET,
  HardpointCategoryEnum.MISSILE_RACKS,
  HardpointCategoryEnum.MODULE,
  HardpointCategoryEnum.MINING_LASERS,
  HardpointCategoryEnum.TRACTOR_BEAMS,
  HardpointCategoryEnum.MISSILES,
  HardpointCategoryEnum.BOMBS,
  HardpointCategoryEnum.ORE_PODS,
]);

// A port whose types name none of those, or, naming no types at all, whose
// category is none of the loadout's.
const takesAPart = (slot: LoadoutSlot) => {
  const types = slot.types.filter(Boolean);

  // An ore pod is a Container, as the shipwright's cargo lifts and canister
  // shelves are; only its category says a loadout fills it.
  if (slot.category === HardpointCategoryEnum.ORE_PODS) return true;

  return types.length
    ? types.some((type) => FITTED_TYPES.has(type))
    : !!slot.category && FITTED_CATEGORIES.has(slot.category);
};

// Shown under a module: a port a loadout fits, or one that holds such ports.
const shown = (slot: LoadoutSlot): boolean =>
  takesAPart(slot) || slot.slots.some(shown);

export const slotName = (name: string) =>
  name
    .replace(/^hardpoint_/, "")
    .replace(/_/g, " ")
    .trim()
    .replace(/\b\w/g, (char) => char.toUpperCase());

// The game's own words for what a part is, `QuantumDrive` read as "Quantum
// Drive"; the sub type where it says more than "UNDEFINED".
const typeName = (component: LoadoutComponentRef) => {
  const name =
    component.subType && component.subType !== "UNDEFINED"
      ? component.subType
      : component.type;

  return name?.replace(/([a-z])([A-Z])/g, "$1 $2");
};

// A figure a part is ranked on, with what it reads before and after a swap.
export interface FigureChange {
  key: string;
  label: string;
  value: string;
  before?: number;
  after?: number;
  deltaLabel?: string;
  tone?: CompareDeltaTone;
}

// Times, delays, cooldowns, draws, fuel burn, signatures, spread and heat read
// better smaller; everything else a part is ranked on reads better larger. A
// key reads as `group.figure` -- `quantumDrives.spoolUpTime`, `signatureEm` --
// so the figure's own name decides.
export const lowerIsBetter = (key: string) => {
  const figure = key.slice(key.lastIndexOf(".") + 1);

  return (
    /^signature/i.test(figure) ||
    /(time|delay|cooldown|consumption|cost|decay|burn)$/i.test(figure) ||
    /(spread|heat)/i.test(figure)
  );
};

// What the ship has of it across every slot, as opposed to a speed or a time,
// which a second part does not add to.
const ADDITIVE = new Set([
  "shields.hp",
  "shields.regen",
  "powerPlants.output",
  "coolers.coolingRate",
  "lifeSupport.output",
  "weapons.burstDps",
  "weapons.sustainedDps",
  "weapons.dps",
  "missiles.damage",
  "powerConsumption",
  "signatureEm",
  "signatureIr",
]);

// What a slot takes, so an empty gun port and an empty turret port of one
// size are never stacked into one row.
const slotKind = (slot: LoadoutSlot) =>
  [slot.category ?? "", ...[...slot.types].sort()].join(",");

const sizeLabel = (slot: LoadoutSlot) => {
  if (slot.maxSize === undefined) return undefined;

  return slot.minSize !== undefined && slot.minSize !== slot.maxSize
    ? `S${slot.minSize}–${slot.maxSize}`
    : `S${slot.maxSize}`;
};

/**
 * The component slots of a fitting, resolved in the browser from what the
 * server has already said: the hull's tree with its stock parts, the saved
 * loadout's tree, and the ports each picked option brings. A slot's children
 * depend only on its path and the part in it, so each answer is kept by both,
 * and swapping a mount back and forth needs no request.
 *
 * A slot nothing is fitted to keeps its stock part, as the server reads it.
 */
export type FittingKnowledge = {
  components: Record<string, LoadoutComponentRef>;
  below: Record<string, Record<string, LoadoutSlot[]>>;
};

export const useComponentFitting = () => {
  const { t, toNumber } = useI18n();

  const statsFor = useHardpointStatsFor();

  // A part read the way the ship page reads it in its slot: the headline
  // first, then the figures its row shows, each with the number behind it.
  const stats = (
    component: LoadoutComponentRef | undefined,
    category?: HardpointCategoryEnum,
  ): HardpointStat[] => {
    if (!component?.typeData) return [];

    const all = statsFor({
      category: (component.category as HardpointCategoryEnum) || category,
      component,
      hardpoints: [],
    } as unknown as Hardpoint).filter((stat) => typeof stat.raw === "number");

    const primary = all.find((stat) => stat.primary);
    const rows = all
      .filter((stat) => stat !== primary && typeof stat.row === "number")
      .sort((a, b) => (a.row ?? 0) - (b.row ?? 0));

    return primary ? [primary, ...rows] : rows;
  };

  const change = (
    key: string,
    before?: number,
    after?: number,
  ): Pick<FigureChange, "deltaLabel" | "tone"> =>
    figureDelta(before, after, lowerIsBetter(key), (value) =>
      String(toNumber(value)),
    );

  // Every figure either part is ranked on, from what the slot holds to what it
  // would hold.
  const compare = (
    from: LoadoutComponentRef | undefined,
    to: LoadoutComponentRef | undefined,
    category?: HardpointCategoryEnum,
  ): FigureChange[] => {
    const before = stats(from, category);
    const after = stats(to, category);
    const keys = [
      ...new Set([...after, ...before].map((stat) => stat.key ?? "")),
    ].filter(Boolean);

    return keys.map((key) => {
      const was = before.find((stat) => stat.key === key);
      const now = after.find((stat) => stat.key === key);

      return {
        key,
        label: (now || was)?.label ?? key,
        value: now?.value ?? "–",
        before: was?.raw,
        after: now?.raw,
        ...change(key, was?.raw, now?.raw),
      };
    });
  };

  // What a part brings, in a word: its headline figure.
  const headline = (
    component: LoadoutComponentRef | undefined,
    category?: HardpointCategoryEnum,
  ) => {
    const primary = stats(component, category)[0];

    return primary ? `${primary.value} ${primary.label}` : undefined;
  };

  const headlineOf = (
    component: LoadoutComponentRef,
    category?: HardpointCategoryEnum,
  ) => {
    const primary = stats(component, category).find((stat) => stat.primary);

    return primary ? { value: primary.value, label: primary.label } : undefined;
  };

  const componentFigure = (component?: LoadoutComponentRef) => {
    if (!component) return undefined;

    const grade = component.gradeLabel
      ? `${t("labels.component.grade")} ${component.gradeLabel}`
      : undefined;
    const quality = [component.itemClassLabel, grade].filter(Boolean).join(" ");

    return (
      [component.size ? `S${component.size}` : undefined, quality]
        .filter(Boolean)
        .join(" · ") || undefined
    );
  };

  // path -> part id -> the slots that part brings there
  const below = ref<Record<string, Record<string, LoadoutSlot[]>>>({});

  const components = ref<Record<string, LoadoutComponentRef>>({});

  const remember = (component?: LoadoutComponentRef) => {
    if (component) components.value[component.id] = component;
  };

  // blueprint id -> the recipe's slots, once fetched
  const recipes = ref<Record<string, BlueprintCostSlot[]>>({});

  const learnRecipe = (blueprintId: string, slots: BlueprintCostSlot[]) => {
    recipes.value[blueprintId] = slots;
  };

  // The part as crafted, where the recipe is in; until then, as catalogued.
  const craft = (component: LoadoutComponentRef, crafted?: CraftedPart) => {
    const recipe = crafted && recipes.value[crafted.blueprintId];
    if (!crafted || !recipe) return component;

    return craftedComponent(
      component,
      recipe,
      (position) => crafted.qualities[position] ?? NEUTRAL_QUALITY,
    );
  };

  const learnBelow = (path: string, partId: string, slots: LoadoutSlot[]) => {
    below.value[path] = { ...below.value[path], [partId]: slots };
  };

  const learn = (slots: LoadoutSlot[] = [], parentPath?: string) => {
    slots.forEach((slot) => {
      const path = parentPath ? `${parentPath}/${slot.name}` : slot.name;
      remember(slot.stock);
      remember(slot.fitted);

      const partId = slot.emptied
        ? undefined
        : (slot.fitted?.id ?? slot.stock?.id);
      if (partId) learnBelow(path, partId, slot.slots);

      learn(slot.slots, path);
    });
  };

  // A module's ports, from the module list the editor already holds: the
  // hull's tree only knows a module's slots once a loadout has saved it there.
  // The parts in modules' ports a recipe makes: the module list carries the
  // flag beside its items, where a slot tree carries it on each part.
  const craftableInModules = ref(new Set<string>());

  const toSlot = (hardpoint: Hardpoint): LoadoutSlot => {
    const part = hardpoint.component as LoadoutComponentRef | undefined;
    const stock = part
      ? {
          ...part,
          craftable: part.craftable ?? craftableInModules.value.has(part.id),
        }
      : undefined;
    remember(stock);

    return {
      name: hardpoint.name,
      hardpointId: hardpoint.id,
      category: hardpoint.category,
      minSize: hardpoint.minSize,
      maxSize: hardpoint.maxSize,
      types: hardpoint.types ?? [],
      editable: hardpoint.editable !== false,
      stock,
      // A port inside a module names what sits in it through the part's own
      // ports, as a ship page's hardpoint row reads them: a missile rack's
      // missile slots are the rack's, not the module's.
      slots: (hardpoint.hardpoints?.length
        ? hardpoint.hardpoints
        : (hardpoint.component?.hardpoints ?? [])
      ).map(toSlot),
    };
  };

  // A module is what its slot holds, as a part is: known by name, so a fitted
  // module slot is not read as empty.
  const learnModules = (
    modules: ModelModule[],
    craftableIds: string[] = [],
  ) => {
    craftableInModules.value = new Set(craftableIds);

    modules.forEach((mod) => {
      remember({
        id: mod.id,
        name: mod.name,
        category: HardpointCategoryEnum.MODULE,
        holoUrl: mod.holoUrl ?? undefined,
        holoTexturedUrl: mod.holoTexturedUrl,
        scKey: mod.scKey,
      });
      if (mod.slot)
        learnBelow(mod.slot, mod.id, (mod.hardpoints ?? []).map(toSlot));
    });
  };

  // What an option brings, unless the slot already knows that part: the trees
  // describe a part as the ship holds it, stock parts inside included, where
  // an option only names its empty ports.
  const learnOption = (path: string, option: LoadoutOption) => {
    remember(option.component);
    option.slots.forEach((slot) => remember(slot.stock));
    if (below.value[path]?.[option.component.id]) return;

    learnBelow(path, option.component.id, option.slots);
  };

  // What the editor knows of the fitted parts, to carry a fitting off the page
  // and back: picks are learned from the picker's options, which the editor
  // does not fetch again for a fitting it is handed.
  const knowledge = (fitted: Record<string, string>): FittingKnowledge => {
    const ids = new Set(Object.values(fitted));

    return {
      components: Object.fromEntries(
        Object.entries(components.value).filter(([id]) => ids.has(id)),
      ),
      below: Object.fromEntries(
        Object.entries(fitted)
          .filter(([path, id]) => below.value[path]?.[id])
          .map(([path, id]) => [path, { [id]: below.value[path][id] }]),
      ),
    };
  };

  const restore = (known?: FittingKnowledge) => {
    if (!known) return;

    Object.values(known.components).forEach(remember);
    Object.entries(known.below).forEach(([path, parts]) =>
      Object.entries(parts).forEach(([id, slots]) =>
        learnBelow(path, id, slots),
      ),
    );
  };

  const resolve = (
    slots: LoadoutSlot[],
    fitted: Record<string, string>,
    crafting: Record<string, CraftedPart> = {},
    parentPath?: string,
  ): FittedSlot[] =>
    slots.map((slot) => {
      const path = parentPath ? `${parentPath}/${slot.name}` : slot.name;
      // A path the loadout emptied holds EMPTIED, which reads as no part.
      const partId =
        path in fitted ? fitted[path] || undefined : slot.stock?.id;
      const part = partId ? components.value[partId] : undefined;
      const crafted = part ? crafting[path] : undefined;

      return {
        path,
        slot,
        content: part ? craft(part, crafted) : undefined,
        crafted,
        // A docked vehicle holds no part of its own; its slots are the port's.
        children: slot.docked
          ? resolve(slot.slots, fitted, crafting, path)
          : partId
            ? resolve(below.value[path]?.[partId] ?? [], fitted, crafting, path)
            : [],
      };
    });

  // The vehicle each slot listed from a docked one belongs to, to name it by.
  const dockedIn = new WeakMap<FittedSlot, string>();

  // The slots a tab lists: the hull's own of its categories, and those inside
  // a fitted module or a docked vehicle -- a combat module's shield is the
  // shields tab's, and so is the Caterpillar command module's.
  const roots = (tree: FittedSlot[], tab: ComponentTab): FittedSlot[] =>
    tree.flatMap((entry) => {
      if (entry.slot.category === HardpointCategoryEnum.MODULE) {
        return roots(entry.children, tab);
      }

      const docked = entry.slot.docked;
      if (docked) {
        const inside = roots(entry.children, tab);
        inside.forEach((child) => dockedIn.set(child, docked.name));

        return inside;
      }

      const category = fittedCategory(entry);

      return category && tab.categories.includes(category) ? [entry] : [];
    });

  // Whether a slot or anything below it can be changed, so a locked mount
  // still shows the guns inside it.
  // Every slot for a part a loadout fits, locked or not -- a slot nothing
  // else fits is shown and disabled rather than left out -- and any slot such
  // a slot sits in.
  const changeable = (entry: FittedSlot): boolean =>
    takesAPart(entry.slot) || entry.children.some(changeable);

  const find = (tree: FittedSlot[], path: string): FittedSlot | undefined => {
    for (const entry of tree) {
      if (entry.path === path) return entry;
      if (path.startsWith(`${entry.path}/`)) return find(entry.children, path);
    }

    return undefined;
  };

  // The figures a ship page's hardpoint row shows beside its gold headline.
  const rowStats = (
    component: LoadoutComponentRef,
    category?: HardpointCategoryEnum,
  ) => stats(component, category).filter((stat) => !stat.primary);

  const socket = (
    entry: FittedSlot,
    fittedOnly: boolean,
    saved?: FittedSlot[],
  ): LoadoutSocketSlot | undefined => {
    const children = entry.children
      .filter(changeable)
      .map((child) => socket(child, fittedOnly, saved))
      .filter((child): child is LoadoutSocketSlot => !!child);

    if (fittedOnly && !entry.content && !children.length) return undefined;

    return {
      id: entry.path,
      label: dockedIn.has(entry)
        ? `${dockedIn.get(entry)} · ${slotName(entry.slot.name)}`
        : slotName(entry.slot.name),
      size: sizeLabel(entry.slot),
      maxSize: entry.slot.maxSize,
      kind: slotKind(entry.slot),
      // Shown for what sits inside it, but nothing else fits it: the game locks
      // it, or the part it came with is the only one made for it.
      locked: !entry.slot.editable || entry.slot.swappable === false,
      lockedBy: !entry.slot.editable
        ? "ship"
        : entry.slot.swappable === false
          ? "noAlternatives"
          : undefined,
      changed: !!saved && changedFrom(find(saved, entry.path), entry),
      item: entry.content
        ? {
            id: entry.content.id,
            name: entry.content.name,
            slug: entry.content.slug,
            crafted: !!entry.crafted,
            recipe: entry.crafted
              ? {
                  blueprint: {
                    id: entry.crafted.blueprintId,
                    slug: entry.crafted.blueprintSlug,
                    name: "",
                  },
                  qualities: entry.crafted.qualities,
                }
              : undefined,
            craftable: !!entry.content.craftable,
            craftingKey: craftingKey(entry.crafted),
            figure: componentFigure(entry.content),
            headline: headlineOf(entry.content, entry.slot.category),
            stats: rowStats(entry.content, entry.slot.category),
          }
        : undefined,
      children,
      members: [entry.path],
    };
  };

  const changedFrom = (before: FittedSlot | undefined, now: FittedSlot) =>
    before?.content?.id !== now.content?.id ||
    craftingKey(before?.crafted) !== craftingKey(now.crafted);

  // What makes two sibling slots the same row: the part in them, the room they
  // offer, and the same again all the way down, under the same names -- a pick
  // on the stack reaches each member's slots by the first member's paths.
  // A part by its name: the game files carry one part as several records, a
  // Constellation's left and right missile racks among them.
  const signature = (slot: LoadoutSocketSlot): string =>
    JSON.stringify([
      slot.item?.name || slot.item?.id,
      slot.item?.craftingKey,
      slot.kind,
      slot.size,
      slot.locked,
      (slot.children ?? []).map((child) => [
        child.id.slice(child.id.lastIndexOf("/") + 1),
        signature(child),
      ]),
    ]);

  /**
   * Identical siblings as one row with a count, the way a ship page stacks
   * identical mounts: a pick on it fills every one -- four shield generators
   * in one go -- and the slots stay one by one in its stack for fitting each
   * alone.
   *
   * Worked top down, so a row under a stack stands for its slot under every
   * member of that stack: `parents` are the paths the row above stands for,
   * and `from` the path of the one this row was built under.
   */
  // Rows built under a stack, their ids told apart from the rows of its first
  // member, which carry the same paths. A row's slots are always read from its
  // `members`, never from its id.
  const asStackRows = (rows: LoadoutSocketSlot[]): LoadoutSocketSlot[] =>
    rows.map((row) => ({
      ...row,
      // Again on a stack within: a stack of missiles under a stack of racks is
      // its own row beside the one under the first rack.
      id: `${row.id}${GROUP_SUFFIX}`,
      children: row.children && asStackRows(row.children),
      stack: row.stack && asStackRows(row.stack),
    }));

  const stacked = (
    slots: LoadoutSocketSlot[],
    parents: string[] = [""],
    from = "",
  ): LoadoutSocketSlot[] => {
    const bySignature = new Map<string, LoadoutSocketSlot[]>();
    slots.forEach((slot) => {
      const key = signature(slot);
      bySignature.set(key, [...(bySignature.get(key) ?? []), slot]);
    });

    const membersOf = (same: LoadoutSocketSlot[]) =>
      parents.flatMap((parent) =>
        same.map((slot) => `${parent}${slot.id.slice(from.length)}`),
      );

    const alone = (slot: LoadoutSocketSlot): LoadoutSocketSlot => {
      const members = membersOf([slot]);

      return {
        ...slot,
        members,
        children: stacked(slot.children ?? [], members, slot.id),
      };
    };

    return [...bySignature.values()].flatMap((same) => {
      const [first] = same;
      const members = membersOf(same);
      if (same.length < 2) return same.map(alone);

      return [
        {
          ...first,
          // Its own id: the first slot's path is also the first row of its
          // stack, and the two have to be told apart while one of them is open.
          id: `${first.id}${GROUP_SUFFIX}`,
          members,
          changed: same.some((slot) => slot.changed),
          // The same for everything below it: the gun under a stack of mounts
          // and the gun under that stack's first mount are different rows, one
          // filling every member and the other its own slot alone.
          children: asStackRows(
            stacked(first.children ?? [], members, first.id),
          ),
          stack: same.map(alone),
        },
      ];
    });
  };

  // One group per tab, holding its hull slots and what sits inside them,
  // nested the way the ship page nests a turret's guns under the turret, and
  // identical slots stacked with a count.
  const groups = (
    tree: FittedSlot[],
    tab: ComponentTab,
    {
      fittedOnly = false,
      saved,
    }: { fittedOnly?: boolean; saved?: FittedSlot[] } = {},
  ): LoadoutSocketGroup[] => {
    const sockets = roots(tree, tab)
      .filter(changeable)
      .map((root) => socket(root, fittedOnly, saved))
      .filter((slot): slot is LoadoutSocketSlot => !!slot);

    const slots = stacked(sockets);

    return slots.length ? [{ key: tab.id, slots }] : [];
  };

  /**
   * What a module brings, as rows under it on the modules tab: its own slots
   * and the parts it comes with, read the way the ship page reads them.
   */
  const moduleContents = (mod: ModelModule): LoadoutSocketSlot[] =>
    stacked(
      (mod.hardpoints ?? [])
        .map(toSlot)
        .filter(shown)
        .map((slot) => {
          const toRow = (
            port: LoadoutSlot,
            path: string,
          ): LoadoutSocketSlot => ({
            id: path,
            label: slotName(port.name),
            size: sizeLabel(port),
            maxSize: port.maxSize,
            kind: slotKind(port),
            locked: true,
            // A port the game locks says so; one a loadout does fit is fitted
            // from its own tab, and listed here only for what the module brings.
            lockedBy: port.editable ? undefined : "ship",
            item: port.stock
              ? {
                  id: port.stock.id,
                  name: port.stock.name,
                  slug: port.stock.slug,
                  figure: componentFigure(port.stock),
                  headline: headlineOf(port.stock, port.category),
                  stats: rowStats(port.stock, port.category),
                }
              : undefined,
            children: port.slots
              .filter(shown)
              .map((child) => toRow(child, `${path}/${child.name}`)),
            members: [path],
          });

          return toRow(slot, `${mod.slot}/${slot.name}`);
        }),
    );

  const hasSlots = (tree: FittedSlot[], tab: ComponentTab) =>
    roots(tree, tab).some(changeable);

  // Every part a tab's slots hold, below locked mounts included.
  const parts = (entries: FittedSlot[]): FittedSlot[] =>
    entries.flatMap((entry) => [
      ...(entry.content ? [entry] : []),
      ...parts(entry.children),
    ]);

  /**
   * The ship's figures for one tab: what its parts add up to, against the
   * fitting as saved. A figure a second part does not add to -- a drive's
   * speed, a missile's lock time -- is shown only where one part sets it.
   */
  const tabFigures = (
    tree: FittedSlot[],
    saved: FittedSlot[],
    tab: ComponentTab,
  ): FigureChange[] => {
    const totals = (entries: FittedSlot[]) => {
      const sums = new Map<
        string,
        { label: string; values: number[]; shown: string; format?: string }
      >();
      parts(roots(entries, tab)).forEach((entry) =>
        stats(entry.content, entry.slot.category).forEach((stat) => {
          const key = stat.key ?? "";
          const total = sums.get(key) ?? {
            label: stat.label,
            values: [],
            shown: stat.value,
            format: stat.format,
          };
          total.values.push(stat.raw as number);
          sums.set(key, total);
        }),
      );

      return new Map(
        [...sums]
          .filter(
            ([key, total]) => ADDITIVE.has(key) || total.values.length === 1,
          )
          .map(([key, total]) => {
            const value = total.values.reduce((sum, entry) => sum + entry, 0);

            // One part's figure reads as the ship page reads it; a sum takes the
            // same number format -- km/s, seconds -- rather than a bare number.
            return [
              key,
              {
                label: total.label,
                value,
                shown:
                  total.values.length === 1
                    ? total.shown
                    : String(
                        toNumber(Math.round(value * 100) / 100, total.format),
                      ),
              },
            ];
          }),
      );
    };

    const now = totals(tree);
    const was = totals(saved);

    return [...now].map(([key, total]) => ({
      key,
      label: total.label,
      value: total.shown,
      before: was.get(key)?.value,
      after: total.value,
      ...change(key, was.get(key)?.value, total.value),
    }));
  };

  /**
   * The ship's hardpoints with the fitting in them, for the figures the ship
   * page works out from a whole ship -- power, cooling, signatures. A slot the
   * loadout covers is rebuilt from the fitting; everything else, thrusters and
   * armor included, stays as the ship has it.
   */
  const graft = (hardpoints: Hardpoint[], tree: FittedSlot[]): Hardpoint[] => {
    const toHardpoint = (entry: FittedSlot, original?: Hardpoint): Hardpoint =>
      ({
        ...original,
        // A port inside a swapped-in part has no record on the ship; its slot
        // path tells two copies of one part apart, where the part's own port
        // id is the same for both.
        id: original?.id ?? entry.path,
        name: entry.slot.name,
        // Two parts crafted apart are two parts on a hardpoint list too, so
        // they never stack into one row reading the first one's figures.
        ...(entry.crafted
          ? {
              groupKey: `${original?.groupKey ?? ""}|${craftingKey(entry.crafted)}`,
            }
          : {}),
        // A port inside a part names no category of its own; the ship's copy
        // does, and failing that the part in it, which is what the figures
        // read a gun or a shield by.
        category:
          gunPortCategory(entry) ??
          (entry.slot.category &&
          entry.slot.category !== HardpointCategoryEnum.UNKNOWN
            ? entry.slot.category
            : (original?.category ??
              (entry.content?.category as HardpointCategoryEnum | undefined))),
        minSize: entry.slot.minSize,
        maxSize: entry.slot.maxSize,
        component: entry.content as Component | undefined,
        // As the editor shows a part's ports: an empty attachment or socket
        // port nothing can be fitted to says nothing on a hardpoint list.
        hardpoints: entry.children
          .filter((child) => !!child.content || changeable(child))
          .map((child) =>
            toHardpoint(
              child,
              original?.hardpoints?.find((hp) => hp.name === child.slot.name),
            ),
          ),
      }) as Hardpoint;

    return hardpoints.map((hardpoint) => {
      const entry = tree.find((root) => root.slot.name === hardpoint.name);

      return entry ? toHardpoint(entry, hardpoint) : hardpoint;
    });
  };

  const placeOf = (lot: OwnedComponent) =>
    lot.inventory
      ? (lot.inventory.vehicleName ?? lot.inventory.name ?? "")
      : t("labels.loadoutPicker.rsiHangar");

  // The parts a slot takes, each with its headline figure and how far that
  // moves from what the slot holds now.
  const options = (
    candidates: LoadoutCandidate[],
    slot: LoadoutSlot,
    fitted?: LoadoutComponentRef,
    selectedId = fitted?.id,
  ): LoadoutPickerOption[] =>
    candidates.map((candidate) => {
      const { id, crafted, owned } = candidate;
      const component = craft(candidate.component, crafted);
      const primary = compare(fitted, component, slot.category)[0];

      return {
        id,
        name: component.name,
        image: component.imageUrl,
        description: [typeName(component), componentFigure(component)]
          .filter(Boolean)
          .join(" · "),
        crafted:
          crafted &&
          t("labels.logistics.crafted.summary", {
            grades: craftedGrades(crafted.qualities).join(" / "),
          }),
        owned: owned.length > 0,
        ownedCount: owned.reduce((sum, lot) => sum + lot.quantity, 0),
        places: owned.map((lot) => ({
          name: placeOf(lot),
          count: lot.quantity,
        })),
        stock: !crafted && component.id === slot.stock?.id,
        figure: headline(component, slot.category),
        delta:
          id !== selectedId && primary?.deltaLabel && primary.tone
            ? { label: primary.deltaLabel, tone: primary.tone }
            : undefined,
        sortValues: sortValues(component, slot.category),
        facets: facetValues(component),
      };
    });

  const spaced = (value?: unknown) =>
    typeof value === "string"
      ? value.replace(/([a-z])([A-Z])/g, "$1 $2")
      : undefined;

  // A gun by its class -- laser repeater, ballistic cannon -- where its data
  // names one, any other part by its type; a missile by what it tracks.
  const facetValues = (component: LoadoutComponentRef) => {
    const data = (component.typeData ?? {}) as Record<string, unknown>;

    return {
      type: spaced(data.weaponClass) ?? typeName(component),
      tracking: spaced(data.trackingSignal),
      grade: component.gradeLabel,
      class: component.itemClassLabel,
    };
  };

  // The filters a slot's parts offer; the picker leaves out any its parts do
  // not differ on.
  const facets = (): LoadoutPickerFacet[] => [
    { key: "type", label: t("labels.loadoutPicker.type") },
    { key: "tracking", label: t("labels.hardpoint.missiles.trackingSignal") },
    { key: "grade", label: t("labels.component.grade") },
    { key: "class", label: t("labels.component.itemClass") },
  ];

  const GRADE_SORT = "grade";

  // Every figure a part is ranked on, then its grade; a grade sorts A
  // first, as the letter reads.
  const sortValues = (
    component: LoadoutComponentRef,
    category?: HardpointCategoryEnum,
  ) => {
    const values: Record<string, number> = Object.fromEntries(
      stats(component, category).map((stat) => [stat.key, stat.raw as number]),
    );
    if (component.gradeLabel) {
      values[GRADE_SORT] = component.gradeLabel.charCodeAt(0);
    }

    return values;
  };

  /**
   * The sorts a slot's parts offer: the headline the ship page ranks that kind
   * of part on, so the list opens best first, the two figures its row shows
   * next, and grade. A figure that reads better smaller sorts smallest first.
   */
  const sorts = (
    candidates: LoadoutOption[],
    slot: LoadoutSlot,
  ): LoadoutPickerSort[] => {
    const figures = new Map<string, string>();
    candidates.forEach(({ component }) =>
      stats(component, slot.category).forEach((stat) => {
        if (stat.key && !figures.has(stat.key)) {
          figures.set(stat.key, stat.label);
        }
      }),
    );

    return [
      ...[...figures].slice(0, 3).map(([key, label]) => ({
        key,
        label,
        ascending: lowerIsBetter(key),
      })),
      { key: GRADE_SORT, label: t("labels.component.grade"), ascending: true },
    ];
  };

  /**
   * The fitting after a pick: the stock part goes back to being the slot's own,
   * nothing takes the stock part out; and
   * whatever sat below the slot goes, since the slots below belong to the part
   * that was there.
   */
  const pick = (
    fitted: Record<string, string>,
    entry: FittedSlot,
    componentId: string | null,
  ) => {
    // The part already there, picked again, changes nothing -- what was fitted
    // inside it stays.
    if ((componentId ?? undefined) === entry.content?.id) return fitted;

    const next = Object.fromEntries(
      Object.entries(fitted).filter(
        ([path]) => !path.startsWith(`${entry.path}/`),
      ),
    );

    if (componentId && componentId !== entry.slot.stock?.id) {
      next[entry.path] = componentId;
    } else if (!componentId && entry.slot.stock) {
      next[entry.path] = EMPTIED;
    } else {
      delete next[entry.path];
    }

    return next;
  };

  // A fitting the tree no longer reaches -- below a part swapped out -- is not
  // saved, as the server would refuse it.
  const reachable = (tree: FittedSlot[], fitted: Record<string, string>) =>
    Object.fromEntries(
      Object.entries(fitted).filter(([path]) => !!find(tree, path)),
    );

  return {
    craft,
    learn,
    learnModules,
    knowledge,
    restore,
    moduleContents,
    learnOption,
    learnRecipe,
    resolve,
    groups,
    hasSlots,
    find,
    options,
    sorts,
    facets,
    pick,
    reachable,
    components,
    compare,
    componentFigure,
    stats,
    tabFigures,
    graft,
  };
};
