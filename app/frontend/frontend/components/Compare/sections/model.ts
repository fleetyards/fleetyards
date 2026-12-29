import { computed, toValue, type MaybeRefOrGetter } from "vue";
import { useCompareFormat } from "@/frontend/components/Compare/format";
import {
  hasRowData,
  valueRows,
  type CompareMetric,
  type CompareSection,
  type CompareTableRow,
  type CompareShip,
} from "@/frontend/components/Compare/types";
import {
  containersOfSize,
  maxContainerSize,
} from "@/frontend/components/CargoGridViewer/capacity";
import { CONTAINER_DEFS } from "@/frontend/components/CargoGridViewer/constants";
import { useLoadoutLines } from "@/frontend/components/Compare/sections/lines";
import {
  type RackSlotGroup,
  groupRackSlots,
  rackSlotCount,
} from "@/frontend/composables/useWeaponRackSlots";
import { useI18n } from "@/shared/composables/useI18n";
import { findQuantumDrive } from "@/frontend/utils/quantumDrive";
import { fociText } from "@/shared/utils/Foci";
import { HardpointCategoryEnum, type Hardpoint } from "@/services/fyApi";

// Sections whose subject is the model itself. Combat, Defense, Hull and the loadout
// compare derived stats instead — see ./loadout.
export const useModelSections = (
  models: MaybeRefOrGetter<CompareShip[]>,
  hardpointsFor: (model: CompareShip) => Hardpoint[],
) => {
  const { t } = useI18n();
  const { number, rounded, uec, dollar, text } = useCompareFormat();
  const { lineRows } = useLoadoutLines(models, hardpointsFor);

  const partRows = (kinds: HardpointCategoryEnum[]) =>
    lineRows(
      kinds.map((key) => ({
        key: `parts-${key}`,
        label: t(`labels.hardpoint.categories.${key}`),
        categories: [key],
      })),
    );

  const subjects = () =>
    toValue(models).map((model) => ({ key: model.key, subject: model }));

  const section = (
    id: string,
    title: string,
    rows: CompareTableRow[],
  ): CompareSection | undefined =>
    hasRowData(rows) ? { id, title, rows } : undefined;

  // ── Views ───────────────────────────────────────────────────────────────────
  // Every silhouette is scaled against the longest ship on screen, so the row reads as
  // a size comparison rather than a strip of thumbnails.
  const viewRow = (
    key: string,
    label: string,
    src: (model: CompareShip) => string | undefined,
  ): CompareTableRow => {
    const list = toValue(models);
    const longest = Math.max(
      ...list.map((model) => model.metrics.fleetchartOffsetLength || 1),
      1,
    );

    return {
      kind: "view",
      key,
      label,
      cells: list.map((model) => ({
        key: model.key,
        src: src(model),
        alt: `${model.name} — ${label}`,
        widthPercent:
          ((model.metrics.fleetchartOffsetLength || 1) * 100) / longest,
      })),
    };
  };

  const views = computed(() =>
    section("views", t("labels.metrics.views"), [
      viewRow(
        "port-view",
        t("labels.model.portView"),
        (model) =>
          (model.media.portViewColored || model.media.portView)?.smallUrl,
      ),
      viewRow(
        "top-view",
        t("labels.model.topView"),
        (model) =>
          (model.media.topViewColored || model.media.topView)?.smallUrl,
      ),
    ]),
  );

  // ── Base ────────────────────────────────────────────────────────────────────
  // Dimensions and mass carry no direction on purpose — a longer or heavier ship is
  // neither better nor worse, and a winner marker there would be an opinion the data
  // does not support.
  const baseMetrics: CompareMetric<CompareShip>[] = [
    {
      key: "manufacturer",
      label: t("model.manufacturer"),
      value: (model) => text(model.manufacturer?.name),
    },
    {
      key: "production-status",
      label: t("model.productionStatus"),
      value: (model) =>
        model.productionStatus
          ? t(`labels.model.productionStatus.${model.productionStatus}`)
          : undefined,
    },
    {
      key: "focus",
      label: t("model.focus"),
      value: (m) => fociText(m, t("labels.model.stealth")),
    },
    {
      key: "classification",
      label: t("model.classification"),
      value: (m) => text(m.classificationLabel),
    },
    {
      key: "size",
      label: t("model.size"),
      value: (m) => text(m.metrics.sizeLabel),
    },
    {
      key: "length",
      label: t("model.length"),
      value: (m) => number(m.metrics.length, "distance"),
    },
    {
      key: "beam",
      label: t("model.beam"),
      value: (m) => number(m.metrics.beam, "distance"),
    },
    {
      key: "height",
      label: t("model.height"),
      value: (m) => number(m.metrics.height, "distance"),
    },
    {
      key: "mass",
      label: t("model.mass"),
      value: (m) => number(m.metrics.mass, "weight"),
    },
    {
      key: "cargo",
      label: t("model.cargo"),
      direction: "higher",
      counts: { unit: "SCU" },
      raw: (m) => m.metrics.maxCargo ?? m.metrics.cargo,
      value: (m) => number(m.metrics.maxCargo ?? m.metrics.cargo, "cargo"),
    },
    {
      key: "price",
      label: t("model.price"),
      direction: "lower",
      html: true,
      raw: (m) => m.price,
      value: (m) => uec(m.price),
    },
    {
      key: "pledge-price",
      label: t("model.pledgePrice"),
      direction: "lower",
      raw: (m) => m.pledgePrice,
      value: (m) => dollar(m.pledgePrice),
    },
  ];

  const base = computed(() =>
    section(
      "base",
      t("labels.metrics.base"),
      valueRows(baseMetrics, subjects()),
    ),
  );

  // ── Crew ────────────────────────────────────────────────────────────────────
  // No direction: a bigger crew is neither better nor worse.
  const crewMetrics: CompareMetric<CompareShip>[] = [
    {
      key: "crew",
      label: t("model.crew"),
      counts: {},
      raw: (m) => m.crew.value ?? undefined,
      value: (m) => number(m.crew.value, "people"),
    },
  ];

  const crew = computed(() =>
    section(
      "crew",
      t("labels.metrics.crew"),
      valueRows(crewMetrics, subjects()),
    ),
  );

  // ── Flight ──────────────────────────────────────────────────────────────────
  const anyGround = (list: CompareShip[]) =>
    list.some((model) => model.metrics.isGroundVehicle);

  const anyFlight = (list: CompareShip[]) =>
    list.some((model) => !model.metrics.isGroundVehicle);

  const speed = (
    key: string,
    label: string,
    pick: (model: CompareShip) => number | undefined,
    visible?: (list: CompareShip[]) => boolean,
  ): CompareMetric<CompareShip> => ({
    key,
    label,
    direction: "higher",
    raw: pick,
    value: (model) => number(pick(model), "speed"),
    visible,
  });

  const rotation = (
    key: string,
    label: string,
    pick: (model: CompareShip) => number | undefined,
  ): CompareMetric<CompareShip> => ({
    key,
    label,
    direction: "higher",
    raw: pick,
    value: (model) => number(pick(model), "rotation"),
    visible: anyFlight,
  });

  const flightMetrics: CompareMetric<CompareShip>[] = [
    speed("scm", t("model.scmSpeed"), (m) => m.speeds.scmSpeed, anyFlight),
    speed(
      "scm-boosted",
      t("model.scmSpeedBoosted"),
      (m) => m.speeds.scmSpeedBoosted,
      anyFlight,
    ),
    speed("max", t("model.maxSpeed"), (m) => m.speeds.maxSpeed, anyFlight),
    speed(
      "reverse-boosted",
      t("model.reverseSpeedBoosted"),
      (m) => m.speeds.reverseSpeedBoosted,
      anyFlight,
    ),
    speed(
      "ground-max",
      t("model.compare.groundMaxSpeed"),
      (m) => m.speeds.groundMaxSpeed,
      anyGround,
    ),
    speed(
      "ground-reverse",
      t("model.compare.groundReverseSpeed"),
      (m) => m.speeds.groundReverseSpeed,
      anyGround,
    ),
    speed(
      "ground-acceleration",
      t("model.groundAcceleration"),
      (m) => m.speeds.groundAcceleration,
      anyGround,
    ),
    rotation("pitch", t("model.pitch"), (m) => m.speeds.pitch),
    rotation("yaw", t("model.yaw"), (m) => m.speeds.yaw),
    rotation("roll", t("model.roll"), (m) => m.speeds.roll),
  ];

  const flight = computed(() =>
    section("flight", t("labels.metrics.speed"), [
      ...valueRows(flightMetrics, subjects()),
      ...partRows([
        HardpointCategoryEnum.MAIN_THRUSTERS,
        HardpointCategoryEnum.RETRO_THRUSTERS,
        HardpointCategoryEnum.VTOL_THRUSTERS,
        HardpointCategoryEnum.MANEUVERING_THRUSTERS,
      ]),
    ]),
  );

  // ── Cargo ───────────────────────────────────────────────────────────────────
  const holdsFor = (model: CompareShip) => model.cargoHolds || [];

  // Prefer the holds we can actually see over the ship-matrix total, the same way the
  // ship page's cargo card does.
  const totalCargo = (model: CompareShip) => {
    const holds = holdsFor(model);

    if (!holds.length) {
      return model.metrics.cargo;
    }

    const sum = holds.reduce((total, hold) => total + (hold.capacity || 0), 0);

    return sum || model.metrics.cargo;
  };

  const cargoMetrics: CompareMetric<CompareShip>[] = [
    {
      key: "cargo-total",
      label: t("model.cargo"),
      direction: "higher",
      counts: { unit: "SCU" },
      raw: totalCargo,
      value: (model) => number(totalCargo(model), "cargo"),
    },
    {
      key: "cargo-max-container",
      label: t("labels.cargoGridViewer.maxContainerSize"),
      direction: "higher",
      counts: { unit: "SCU" },
      raw: (model) => maxContainerSize(holdsFor(model)),
      value: (model) => {
        const size = maxContainerSize(holdsFor(model));

        return size ? `${size} SCU` : undefined;
      },
    },
    ...CONTAINER_DEFS.map<CompareMetric<CompareShip>>((def) => ({
      key: `cargo-container-${def.size}`,
      label: t("labels.compare.containersOfSize", { size: def.size }),
      direction: "higher",
      unit: "×",
      counts: {},
      raw: (model) => {
        const holds = holdsFor(model);

        return holds.length ? containersOfSize(holds, def.size) : undefined;
      },
      value: (model) => {
        const count = containersOfSize(holdsFor(model), def.size);

        return count > 0 ? String(count) : undefined;
      },
      // A container size nothing on screen can take is noise, not information.
      visible: (list) =>
        list.some((model) => containersOfSize(holdsFor(model), def.size) > 0),
    })),
  ];

  const cargo = computed(() =>
    section("cargo", t("labels.metrics.cargo"), [
      ...valueRows(cargoMetrics, subjects()),
      ...partRows([HardpointCategoryEnum.CARGOGRID]),
    ]),
  );

  // ── Weapon racks ────────────────────────────────────────────────────────────
  const racksFor = (model: CompareShip) => model.weaponRacks || [];

  const rackSlots = (
    key: string,
    label: string,
    pick: (model: CompareShip) => number,
  ): CompareMetric<CompareShip> => ({
    key,
    label,
    direction: "higher",
    counts: {},
    // A ship without racks in the game files has an interior that predates them,
    // which is no zero to rank.
    raw: (model) => pick(model) || undefined,
    value: (model) => number(pick(model) || undefined),
  });

  // By the largest item a slot takes, so a slot for S2 to S4 and one for S0 to
  // S4 share a row: exact ranges rarely line up between ships.
  const rackKind = (group: RackSlotGroup) =>
    `${group.categories.join("+")}-s${group.maxSize}`;

  const rackKindMetrics = () => {
    const kinds = new Map(
      groupRackSlots(toValue(models).flatMap(racksFor)).map((group) => [
        rackKind(group),
        group,
      ]),
    );

    return [...kinds].map(([kind, { categories, maxSize }]) => {
      const names = categories
        .map((category) => t(`labels.weaponRacks.categories.${category}`))
        .join(" / ");
      const size = t("labels.weaponRacks.size", { size: maxSize });

      return rackSlots(`weapon-rack-${kind}`, `${names} ${size}`, (model) =>
        groupRackSlots(racksFor(model))
          .filter((group) => rackKind(group) === kind)
          .reduce((sum, group) => sum + group.count, 0),
      );
    });
  };

  const weaponRacks = computed(() =>
    section(
      "weapon-racks",
      t("labels.model.weaponRacks"),
      valueRows(
        [
          rackSlots(
            "weapon-rack-slots",
            t("labels.weaponRacks.slots"),
            (model) => rackSlotCount(racksFor(model)),
          ),
          ...rackKindMetrics(),
        ],
        subjects(),
      ),
    ),
  );

  // ── Fuel & quantum ──────────────────────────────────────────────────────────
  // Max jump range on a full tank: quantum fuel (SCU) × 1000 / the drive's per-Gm
  // consumption (mSCU/Gm). Matches erkul.games and spviewer.eu.
  const quantumRange = (model: CompareShip) => {
    const tank = model.metrics.quantumFuelTankSize;
    const consumption = findQuantumDrive(
      hardpointsFor(model),
    )?.quantumFuelConsumption;

    if (!tank || !consumption) {
      return undefined;
    }

    return (tank * 1000) / consumption;
  };

  const crossSection = (model: CompareShip, axis: "x" | "y" | "z") =>
    model.metrics.signatureCrossSection?.[axis];

  const axisMetric = (axis: "x" | "y" | "z"): CompareMetric<CompareShip> => ({
    key: `cross-section-${axis}`,
    label: t(`labels.compare.crossSection.${axis}`),
    // A smaller radar cross-section is harder to detect and harder to hit.
    direction: "lower",
    raw: (model) => crossSection(model, axis),
    value: (model) => number(crossSection(model, axis)),
    visible: (list) => list.some((model) => !!crossSection(model, axis)),
  });

  const fuelMetrics: CompareMetric<CompareShip>[] = [
    {
      key: "hydrogen-fuel",
      label: t("model.hydrogenFuelTankSize"),
      direction: "higher",
      raw: (m) => m.metrics.hydrogenFuelTankSize,
      value: (m) => number(m.metrics.hydrogenFuelTankSize, "cargo"),
    },
    {
      key: "quantum-fuel",
      label: t("model.quantumFuelTankSize"),
      direction: "higher",
      raw: (m) => m.metrics.quantumFuelTankSize,
      value: (m) => number(m.metrics.quantumFuelTankSize, "cargo"),
    },
    {
      key: "quantum-range",
      label: t("labels.hardpoint.quantumDrives.range"),
      unit: "Gm",
      direction: "higher",
      raw: quantumRange,
      value: (model) => rounded(quantumRange(model), "integer"),
    },
    {
      key: "weapon-pool",
      label: t("labels.compare.weaponPoolSize"),
      direction: "higher",
      raw: (m) => m.metrics.weaponPoolSize,
      value: (m) => rounded(m.metrics.weaponPoolSize, "integer"),
    },
    axisMetric("x"),
    axisMetric("y"),
    axisMetric("z"),
  ];

  const fuel = computed(() =>
    section("fuel", t("labels.compare.fuelAndQuantum"), [
      ...valueRows(fuelMetrics, subjects()),
      ...partRows([
        HardpointCategoryEnum.QUANTUMDRIVE,
        HardpointCategoryEnum.JUMPDRIVE,
        HardpointCategoryEnum.FUEL_INTAKES,
        HardpointCategoryEnum.EXTERNAL_FUEL_TANKS,
      ]),
    ]),
  );

  return { views, base, crew, flight, cargo, weaponRacks, fuel };
};
