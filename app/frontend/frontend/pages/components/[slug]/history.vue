<script lang="ts">
export default {
  name: "ComponentHistoryPage",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import Empty from "@/shared/components/Empty/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useMetaInfo } from "@/shared/composables/useMetaInfo";
import {
  type Component,
  type ComponentBuildChange,
  useComponentChanges as useComponentChangesQuery,
} from "@/services/fyApi";

type Props = {
  component: Component;
};

const props = defineProps<Props>();

const { t, tExists, l, toNumber } = useI18n();

const { updateMetaInfo } = useMetaInfo();

const route = useRoute();

const slug = computed(() => route.params.slug as string);

const { data: changes } = useComponentChangesQuery(slug);

const metaTitle = computed(() =>
  t("title.componentHistory", { name: props.component.name }),
);

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "components" },
    label: t("nav.components.index"),
  },
  {
    to: { name: "component", params: { slug: slug.value } },
    label: props.component.name,
  },
]);

/*
 * One group per patch, newest first. The endpoint already orders by
 * `recordedAt` and then by field, so the groups come out in order and the rows
 * inside them stay alphabetical -- building a Map preserves that insertion
 * order rather than re-sorting it here.
 */
const patches = computed(() => {
  const groups = new Map<string, ComponentBuildChange[]>();

  (changes.value ?? []).forEach((change) => {
    const rows = groups.get(change.toVersion);

    if (rows) {
      rows.push(change);
    } else {
      groups.set(change.toVersion, [change]);
    }
  });

  return [...groups.entries()].map(([version, rows]) => ({ version, rows }));
});

/*
 * The hardpoint labels are mostly scoped by the kind of part they describe --
 * `labels.hardpoint.weapons.fireRate`, not `labels.hardpoint.fireRate` -- so a
 * metric is looked up under its category's scope first. Only the figures every
 * powered item carries (`powerConsumption`, `signatureEm`) are flat, which is
 * what the unscoped attempt after it is for.
 *
 * Not every key resolves, and that is expected rather than a gap to paper over:
 * `useComponentStats` derives its own vocabulary, so a shield's `max_health`
 * reads as `shields.hp` there and no lookup from the raw key can find it. Those
 * fall back to the game's own name made readable, which is honest -- and better
 * than showing a reader `component_sub_type`.
 */
const METRIC_SCOPES: Record<string, string> = {
  armor: "armor",
  cooler: "coolers",
  fuel_intakes: "fuelIntakes",
  fueltanks: "fuelTanks",
  jumpdrive: "jumpDrives",
  missile_racks: "missiles",
  ore_pods: "utility",
  powerplant: "powerPlants",
  quantumdrive: "quantumDrives",
  quantumenforcementdevice: "quantumEnforcement",
  radar: "radar",
  refuel_boom: "refuelBoom",
  selfdestruct: "selfDestruct",
  shieldgenerator: "shields",
  thrusters: "thrusters",
  utility: "utility",
  weapons: "weapons",
};

const DURABILITY_PREFIX = "durability.";

const isDurability = (change: ComponentBuildChange) =>
  change.field.startsWith(DURABILITY_PREFIX);

// `durability.self_repair.time` -> `selfRepairTime`.
const camelize = (path: string) =>
  path.replace(/[._](\w)/g, (_, character: string) => character.toUpperCase());

const fieldLabel = (change: ComponentBuildChange) => {
  if (isDurability(change)) {
    const path = `labels.component.durabilityChanges.${camelize(
      change.field.slice(DURABILITY_PREFIX.length),
    )}`;
    if (tExists(path)) return t(path);
  }

  const key = camelize(change.field);

  const scope = props.component.category
    ? METRIC_SCOPES[props.component.category]
    : undefined;

  const paths = change.metric
    ? [scope && `labels.hardpoint.${scope}.${key}`, `labels.hardpoint.${key}`]
    : [`labels.component.${key}`, `labels.hardpoint.${key}`];

  const path = paths.find((candidate) => candidate && tExists(candidate)) as
    | string
    | undefined;

  if (path) {
    return t(path);
  }

  const words = change.field.replace(/_/g, " ");

  return words.charAt(0).toUpperCase() + words.slice(1);
};

// Null means the build did not carry the fact at all -- on the old side a fact
// the patch introduced, on the new side one it took away. Neither is a value,
// and printing an empty cell for them would read as a blank rather than an
// absence.
const displayValue = (value?: string | null) => value ?? "—";

// Durability is stored as the game writes it: a share of damage taken or of
// health as a fraction, and every figure as a float. Read as the component
// page shows them -- "10%" rather than "0.1", "630" rather than "630.0".
const isRatio = (field: string) =>
  field.includes(".resistances.") || field.endsWith("_ratio");

const changeValue = (change: ComponentBuildChange, value?: string | null) => {
  if (value == null || !isDurability(change)) return displayValue(value);

  const number = Number(value);
  if (!Number.isFinite(number)) return value;

  if (isRatio(change.field)) return `${Math.round(number * 100)}%`;

  // `toNumber` reads zero as "not available", and a figure dropping to zero
  // is a change worth reading as one.
  return number === 0 ? "0" : String(toNumber(number));
};

const date = (value?: string | null) =>
  value ? l(value, "datetime.formats.date") : "—";

const updateTitle = () =>
  updateMetaInfo({
    title: metaTitle.value,
    description: props.component.description || undefined,
  });

onMounted(() => updateTitle());

watch(() => props.component, updateTitle);
</script>

<template>
  <div class="component-history">
    <BreadCrumbs :crumbs="crumbs" />
    <h1>{{ metaTitle }}</h1>

    <!-- Recording starts with the next load, so a component with nothing here
         is the normal case for a while rather than a fault. -->
    <Empty
      v-if="!patches.length"
      inline
      hide-actions
      :name="t('headlines.component.history')"
    >
      <template #info>{{ t("labels.component.notRecordedYet") }}</template>
    </Empty>

    <Panel v-for="patch in patches" v-else :key="patch.version">
      <PanelHeading :level="HeadingLevelEnum.H2">
        {{ patch.version }}
        <span class="component-history__date">
          {{ date(patch.rows[0].recordedAt) }}
        </span>
      </PanelHeading>
      <PanelBody>
        <ul class="component-history__list" data-test="component-changes">
          <li v-for="change in patch.rows" :key="change.id">
            <span class="component-history__field">
              {{ fieldLabel(change) }}
            </span>
            <span class="component-history__values">
              {{ changeValue(change, change.oldValue) }}
              →
              {{ changeValue(change, change.newValue) }}
            </span>
          </li>
        </ul>
      </PanelBody>
    </Panel>
  </div>
</template>

<style lang="scss" scoped>
.component-history__date {
  margin-left: 0.5rem;
  color: var(--color-text-dim);
  font-size: 0.875rem;
}

.component-history__list {
  margin: 0;
  padding: 0;
  list-style: none;

  li {
    display: flex;
    justify-content: space-between;
    gap: 1rem;
    padding: 0.5rem 0;
    border-bottom: 1px solid rgb(255 255 255 / 8%);

    &:last-child {
      border-bottom: 0;
    }
  }
}

.component-history__values {
  color: var(--color-text-dim);
  text-align: right;
}
</style>
