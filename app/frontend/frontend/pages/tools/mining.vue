<script lang="ts">
export default {
  name: "MiningReachPage",
};
</script>

<script lang="ts" setup>
import debounce from "lodash.debounce";
import ToolsShareBtn from "@/frontend/components/Tools/ShareBtn/index.vue";
import ToolsIntro from "@/frontend/components/Tools/Intro/index.vue";
import AsyncData from "@/shared/components/AsyncData.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import Select from "@/shared/components/base/Select/index.vue";
import Slider from "@/shared/components/base/Slider/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import {
  InputAlignmentsEnum,
  InputTypesEnum,
} from "@/shared/components/base/FormInput/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useSavedQuery } from "@/shared/composables/useSavedQuery";
import { useOreFigures } from "@/frontend/composables/useOreFigures";
import {
  CrackVerdict,
  crackVerdict,
  loadoutPower,
  maxMass,
  resistanceFactor,
  type MiningHead,
} from "@/frontend/utils/crackRule";
import {
  MiningCategoryEnum,
  useMiningReach,
  type MiningModule,
} from "@/services/fyApi";

const { t } = useI18n();
const { amount, mass, scuRange } = useOreFigures();

const CATEGORIES = Object.values(MiningCategoryEnum);

const CATEGORY_ICONS: Record<MiningCategoryEnum, string> = {
  [MiningCategoryEnum.SHIP]: "fa-light fa-rocket",
  [MiningCategoryEnum.VEHICLE]: "fa-light fa-truck-monster",
  [MiningCategoryEnum.HAND]: "fa-light fa-hand",
};

const { data: catalogue, ...asyncStatus } = useMiningReach();

const route = useRoute();
const router = useRouter();

const queryValue = (key: string) => {
  const value = [route.query[key]].flat()[0];

  return typeof value === "string" && value ? value : undefined;
};

const clampedResistance = (value: number | string | undefined) => {
  const number = Number(value);

  return Number.isFinite(number) ? Math.min(100, Math.max(0, number)) : 0;
};

const DEFAULT_CATEGORY = MiningCategoryEnum.SHIP;

const category = ref<MiningCategoryEnum>(
  CATEGORIES.find((value) => value === queryValue("category")) ??
    DEFAULT_CATEGORY,
);
const headSlug = ref<string | undefined>(queryValue("head"));
// By slot, so an empty one keeps its place in the list.
const moduleSlugs = ref<(string | undefined)[]>(
  (queryValue("modules") ?? "").split(",").map((slug) => slug || undefined),
);
const resistance = ref(clampedResistance(queryValue("resistance")));

// A head as the calculator needs it, whichever tool it sits on.
type Head = MiningHead & {
  slug: string;
  name: string;
  moduleSlots: number;
  models: string[];
};

const heads = computed<Head[]>(() => {
  const data = catalogue.value;
  if (!data) return [];

  if (category.value === MiningCategoryEnum.HAND) {
    return data.tools.map((tool) => ({
      slug: tool.slug,
      name: tool.name,
      fracturePower: tool.fracturePower,
      resistanceModifier: tool.resistanceModifier,
      moduleSlots: 0,
      models: [],
    }));
  }

  return data.lasers
    .filter((laser) => laser.category === category.value)
    .map((laser) => ({
      slug: laser.slug,
      name: laser.name,
      fracturePower: laser.fracturePower,
      resistanceModifier: laser.resistanceModifier,
      moduleSlots: laser.moduleSlots,
      models: laser.models.map((model) => model.name),
    }));
});

const headOptions = computed(() =>
  heads.value.map((head) => ({
    label: head.name,
    value: head.slug,
  })),
);

const defaultHeadSlug = computed(
  () =>
    [...heads.value].sort((a, b) => b.models.length - a.models.length)[0]?.slug,
);

// Opens on the head the most ships carry, so the page answers something
// before the reader has picked anything. A pick that is still on offer is
// kept, so a refetch of the catalogue does not undo the reader's loadout.
const pickDefaultHead = () => {
  // Until the catalogue is in, a head from the address cannot be told from one
  // that is gone.
  if (!catalogue.value) return;

  if (heads.value.some((item) => item.slug === headSlug.value)) return;

  headSlug.value = defaultHeadSlug.value;
};

// Modules belong to the head they were picked for. Watched before the default
// is picked, which a cached catalogue does right here.
watch(headSlug, () => {
  moduleSlugs.value = [];
});

watch(heads, pickDefaultHead, { immediate: true });

// Only what differs from how the page opens.
const pageQuery = computed(() => {
  const query: Record<string, string> = {};
  const picked = moduleSlugs.value.some(Boolean);

  if (category.value !== DEFAULT_CATEGORY) query.category = category.value;
  // Modules are dropped with their head, so they never travel without it.
  if (headSlug.value && (picked || headSlug.value !== defaultHeadSlug.value)) {
    query.head = headSlug.value;
  }
  if (picked) query.modules = moduleSlugs.value.join(",");
  if (resistance.value) query.resistance = String(resistance.value);

  return query;
});

// Dragging the slider would otherwise rewrite the address on every step.
const syncUrl = debounce(() => {
  // Already on the way out, the address is another page's to write.
  if (route.name !== "mining-reach") return;

  void router.replace({ query: pageQuery.value });
}, 300);

watch(pageQuery, syncUrl);

// While the next page still loads, writing this one's address would call the
// way there off.
onBeforeRouteLeave(() => syncUrl.cancel());

onUnmounted(() => syncUrl.cancel());

useSavedQuery(() => pageQuery.value);

const head = computed(() =>
  heads.value.find((item) => item.slug === headSlug.value),
);

const moduleOptions = computed(() =>
  (catalogue.value?.modules || []).map((item) => ({
    label: moduleLabel(item),
    value: item.slug,
  })),
);

const signed = (value: number) => `${value > 0 ? "+" : ""}${amount(value)} %`;

const moduleLabel = (item: MiningModule) => {
  const changes = [
    item.fracturePower == null
      ? undefined
      : t("labels.miningReach.modulePower", {
          value: signed(item.fracturePower),
        }),
    item.resistanceModifier == null
      ? undefined
      : t("labels.miningReach.moduleResistance", {
          value: signed(item.resistanceModifier),
        }),
  ].filter(Boolean);

  const activation = t(`labels.miningReach.activation.${item.activation}`);

  return `${item.name} · ${activation} · ${changes.join(", ")}`;
};

const modules = computed(() =>
  moduleSlugs.value
    .slice(0, head.value?.moduleSlots || 0)
    .map((slug) => catalogue.value?.modules.find((item) => item.slug === slug))
    .filter((item): item is MiningModule => Boolean(item)),
);

const setModule = (index: number, slug?: string) => {
  const next = [...moduleSlugs.value];
  next[index] = slug;
  moduleSlugs.value = next;
};

const power = computed(() =>
  head.value ? loadoutPower(head.value, modules.value) : 0,
);

const factor = computed(() =>
  head.value ? resistanceFactor(head.value, modules.value) : 1,
);

const rocks = computed(() =>
  (catalogue.value?.rocks || []).filter(
    (rock) => rock.category === category.value,
  ),
);

// Every category divides by the same decay today, but each rock states its
// own, so the reach is worked out per rock rather than assumed.
const decay = computed(
  () => rocks.value.find((rock) => rock.decayPerMass != null)?.decayPerMass,
);

const reach = computed(() =>
  decay.value == null
    ? undefined
    : maxMass(power.value, factor.value, resistance.value / 100, decay.value),
);

// Where the reach falls along a rock's mass range, so a reader sees how much
// of "lighter ones crack" is lighter.
const reachShare = (min: number, max: number, rockReach: number) => {
  if (max <= min) return rockReach >= max ? 100 : 0;

  return Math.min(100, Math.max(0, ((rockReach - min) / (max - min)) * 100));
};

const verdicts = computed(() =>
  rocks.value.map((rock) => {
    const rockReach =
      rock.decayPerMass == null
        ? undefined
        : maxMass(
            power.value,
            factor.value,
            resistance.value / 100,
            rock.decayPerMass,
          );
    const verdict = crackVerdict(rock, rockReach);
    const sized =
      verdict !== CrackVerdict.UNKNOWN &&
      rock.massMin != null &&
      rock.massMax != null;

    return {
      rock,
      verdict,
      scu: scuRange(rock.scuMin, rock.scuMax),
      massMin: sized ? mass(rock.massMin as number) : undefined,
      massMax: sized ? mass(rock.massMax as number) : undefined,
      share: sized
        ? reachShare(
            rock.massMin as number,
            rock.massMax as number,
            rockReach as number,
          )
        : undefined,
    };
  }),
);

const GROUP_ORDER = [
  CrackVerdict.ALL,
  CrackVerdict.SOME,
  CrackVerdict.NONE,
  CrackVerdict.UNKNOWN,
];

const groups = computed(() =>
  GROUP_ORDER.map((verdict) => ({
    verdict,
    rocks: verdicts.value.filter((entry) => entry.verdict === verdict),
  })).filter((group) => group.rocks.length),
);

// Rounded so a product of factors that lands near 1 does not read as float
// noise like "+0.00000000000002 %".
const resistanceModifier = computed(
  () => Math.round((factor.value - 1) * 10000) / 100,
);

const clampResistance = (value: number | string | undefined) => {
  resistance.value = clampedResistance(value);
};

const resistanceMarks = (value: number) =>
  value % 25 === 0 ? { label: `${value}%` } : false;
</script>

<template>
  <Heading>{{ t("headlines.tools.miningReach") }}</Heading>
  <ToolsIntro>
    <p class="mining-reach__intro">{{ t("labels.miningReach.intro") }}</p>
    <template #actions>
      <ToolsShareBtn :query="pageQuery" />
    </template>
  </ToolsIntro>

  <AsyncData :async-status="asyncStatus">
    <template #resolved>
      <div class="mining-reach">
        <div class="mining-reach__bench">
          <Panel>
            <PanelHeading :level="HeadingLevelEnum.H2">
              {{ t("labels.miningReach.loadout") }}
            </PanelHeading>
            <PanelBody class="mining-reach__loadout">
              <BtnGroup segmented block :aria-label="t('labels.ore.category')">
                <Btn
                  v-for="value in CATEGORIES"
                  :key="value"
                  :active="category === value"
                  :data-test="`mining-reach-category-${value}`"
                  @click="category = value"
                >
                  <i :class="CATEGORY_ICONS[value]" />
                  {{ t(`labels.ore.categories.${value}`) }}
                </Btn>
              </BtnGroup>

              <div class="mining-reach__head">
                <Select
                  v-model="headSlug"
                  name="head"
                  :options="headOptions"
                  :label="t('labels.miningReach.head')"
                  :nullable="false"
                  data-test="mining-reach-head"
                />
                <p
                  v-if="head?.models.length"
                  class="mining-reach__mounted"
                  data-test="mining-reach-mounted"
                >
                  <i class="fa-light fa-rocket" />
                  {{
                    t("labels.miningReach.mountedOn", {
                      models: head.models.join(", "),
                    })
                  }}
                </p>
              </div>

              <div v-if="head?.moduleSlots" class="mining-reach__slots">
                <span class="mining-reach__micro">
                  {{ t("labels.miningReach.moduleSlots") }} ·
                  {{ head.moduleSlots }}
                </span>
                <div
                  v-for="index in head.moduleSlots"
                  :key="`${headSlug}-${index}`"
                  class="mining-reach__slot"
                >
                  <span class="mining-reach__slot-number" aria-hidden="true">
                    {{ index }}
                  </span>
                  <Select
                    class="mining-reach__slot-select"
                    :name="`module-${index}`"
                    :model-value="moduleSlugs[index - 1]"
                    :options="moduleOptions"
                    :label="t('labels.miningReach.module', { number: index })"
                    translation-key="miningModule"
                    no-label
                    :data-test="`mining-reach-module-${index}`"
                    @update:model-value="setModule(index - 1, $event as string)"
                  />
                </div>
              </div>

              <div class="mining-reach__resistance">
                <FormInput
                  class="mining-reach__resistance-input"
                  :model-value="resistance"
                  name="resistance"
                  :label="t('labels.miningReach.resistance')"
                  :type="InputTypesEnum.NUMBER"
                  :alignment="InputAlignmentsEnum.RIGHT"
                  suffix="%"
                  data-test="mining-reach-resistance"
                  @update:model-value="clampResistance"
                />
                <div class="mining-reach__resistance-slider">
                  <Slider
                    v-model="resistance"
                    :min="0"
                    :max="100"
                    :marks="resistanceMarks"
                    :label="t('labels.miningReach.resistance')"
                  />
                </div>
              </div>
              <p class="mining-reach__hint">
                {{ t("labels.miningReach.resistanceHint") }}
              </p>
            </PanelBody>
          </Panel>
        </div>

        <div class="mining-reach__result">
          <Panel>
            <PanelHeading :level="HeadingLevelEnum.H2">
              {{ t("labels.miningReach.result") }}
            </PanelHeading>
            <PanelBody class="mining-reach__outcome">
              <div class="mining-reach__headline">
                <p class="mining-reach__reach" data-test="mining-reach-result">
                  <template v-if="reach != null">{{ mass(reach) }}</template>
                  <template v-else>–</template>
                </p>
                <div class="mining-reach__tiles">
                  <div class="mining-reach__tile">
                    <span class="mining-reach__micro">
                      {{ t("labels.miningReach.fracturePower") }}
                    </span>
                    <span
                      class="mining-reach__value"
                      data-test="mining-reach-power"
                    >
                      {{ amount(power) }}
                    </span>
                  </div>
                  <div class="mining-reach__tile">
                    <span class="mining-reach__micro">
                      {{ t("labels.miningReach.resistanceModifier") }}
                    </span>
                    <span
                      class="mining-reach__value"
                      data-test="mining-reach-modifier"
                    >
                      {{ signed(resistanceModifier) }}
                    </span>
                  </div>
                </div>
              </div>

              <p v-if="groups.length" class="mining-reach__legend">
                <span class="mining-reach__legend-mark" aria-hidden="true" />
                {{ t("labels.miningReach.reachLegend") }}
              </p>

              <section
                v-for="group in groups"
                :key="group.verdict"
                class="mining-reach__group"
                :class="`mining-reach__group--${group.verdict}`"
                :data-test="`mining-reach-group-${group.verdict}`"
              >
                <h3 class="mining-reach__group-title">
                  {{ t(`labels.miningReach.verdicts.${group.verdict}`) }}
                  <span class="mining-reach__group-count">
                    {{ group.rocks.length }}
                  </span>
                </h3>
                <ul class="mining-reach__rocks">
                  <li
                    v-for="(
                      { rock, scu, massMin, massMax, share }, index
                    ) in group.rocks"
                    :key="`${rock.name}-${rock.setting}-${index}`"
                    class="mining-reach__rock"
                    data-test="mining-reach-rock"
                  >
                    <div class="mining-reach__rock-title">
                      <span class="mining-reach__rock-name">{{
                        rock.name
                      }}</span>
                      <span class="mining-reach__rock-meta">
                        <template v-if="rock.setting">
                          {{ t(`labels.ore.settings.${rock.setting}`) }}
                        </template>
                        <template v-if="rock.setting && scu"> · </template>
                        <template v-if="scu">{{ scu }}</template>
                      </span>
                    </div>
                    <div
                      v-if="share != null"
                      class="mining-reach__range"
                      data-test="mining-reach-range"
                    >
                      <div class="mining-reach__track">
                        <div
                          class="mining-reach__fill"
                          :style="{ width: `${share}%` }"
                        />
                        <div
                          v-if="group.verdict === CrackVerdict.SOME"
                          class="mining-reach__marker"
                          :style="{ left: `${share}%` }"
                        />
                      </div>
                      <div class="mining-reach__range-ends">
                        <span>{{ massMin }}</span>
                        <span>{{ massMax }}</span>
                      </div>
                    </div>
                  </li>
                </ul>
                <p
                  v-if="group.verdict === CrackVerdict.UNKNOWN"
                  class="mining-reach__hint"
                >
                  {{ t("labels.miningReach.unknownHint") }}
                </p>
              </section>
              <p
                v-if="!groups.length"
                class="mining-reach__hint"
                data-test="mining-reach-no-rocks"
              >
                {{ t("labels.miningReach.noRocks") }}
              </p>
            </PanelBody>
          </Panel>
        </div>
      </div>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
.mining-reach {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  gap: 0 24px;

  &__intro {
    max-width: 72ch;
    color: var(--color-text-dim, #959595);
  }

  &__bench {
    flex: 1 1 380px;
    min-width: 0;
  }

  &__result {
    flex: 999 1 560px;
    min-width: 0;
  }

  &__loadout,
  &__outcome {
    display: flex;
    flex-direction: column;
    gap: 20px;
  }

  &__head {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  &__mounted {
    margin: 0;
    font-size: 0.8125rem;
    color: var(--color-text-dim, #959595);

    i {
      margin-right: 6px;
      color: var(--color-muted, #7a8288);
    }
  }

  &__tiles {
    display: grid;
    flex: 1 1 260px;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 8px;
  }

  &__tile {
    display: flex;
    flex-direction: column;
    gap: 2px;
    min-width: 0;
    padding: 10px 12px;
    background-color: var(--color-gray-black, #1a1d21);
    border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
    border-radius: var(--radius-control, 8px);
  }

  &__micro {
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 10px;
    line-height: 1.3;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--color-text-dim, #959595);
  }

  &__value {
    font-size: 13.5px;
    font-weight: 600;
    line-height: 1.3;
    font-variant-numeric: tabular-nums;
    color: var(--color-lifted, #eee);
  }

  &__slots {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  &__slot {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 8px 8px 8px 12px;
    background-color: var(--color-gray-black, #1a1d21);
    border: 1px dashed var(--color-edge, rgb(122 130 136 / 0.5));
    border-radius: var(--radius-surface-slim, 12px);
  }

  &__slot-number {
    width: 12px;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 12px;
    line-height: 1;
    text-align: center;
    color: var(--color-text-dim, #959595);
  }

  &__slot-select {
    flex: 1 1 auto;
    min-width: 0;
    margin-bottom: 0;
  }

  &__resistance {
    display: flex;
    align-items: flex-end;
    gap: 16px;
  }

  &__resistance-input {
    flex: 0 0 132px;
    margin-bottom: 0;
  }

  &__resistance-slider {
    display: flex;
    flex: 1 1 auto;
    flex-direction: column;
    justify-content: center;
    min-width: 0;
    height: var(--field-h, 43px);
  }

  &__hint {
    margin: 0;
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__headline {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-end;
    gap: 12px 24px;
  }

  &__reach {
    margin: 0;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 3rem;
    line-height: 1;
    font-variant-numeric: tabular-nums;
    color: var(--color-lifted, #eee);
  }

  &__legend {
    margin: 0;
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__legend-mark {
    display: inline-block;
    width: 2px;
    height: 10px;
    margin-right: 6px;
    vertical-align: middle;
    background-color: var(--color-lifted, #eee);
  }

  &__group {
    display: flex;
    flex-direction: column;
    gap: 10px;
  }

  &__group-title {
    display: flex;
    align-items: baseline;
    gap: 8px;
    margin: 0;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 11px;
    font-weight: 400;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--color-text-dim, #959595);
  }

  &__group-count {
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }

  &__rocks {
    display: flex;
    flex-direction: column;
    gap: var(--list-row-gap, 8px);
    margin: 0;
    padding: 0;
    list-style: none;
  }

  &__rock {
    display: grid;
    grid-template-columns: minmax(150px, 1fr) minmax(180px, 2fr);
    align-items: center;
    gap: 6px 20px;
    padding: 10px 14px;
    background-color: var(--color-control, rgb(39 43 48 / 0.9));
    border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
    border-radius: var(--radius-surface-slim, 12px);

    @media (width <= 575.98px) {
      grid-template-columns: minmax(0, 1fr);
    }
  }

  &__rock-title {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }

  &__rock-name {
    font-size: 0.875rem;
    font-weight: 600;
    color: var(--color-lifted, #eee);
  }

  &__rock-meta {
    font-size: 0.75rem;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }

  &__range {
    display: flex;
    flex-direction: column;
    gap: 5px;
    min-width: 0;
  }

  &__track {
    position: relative;
    height: 6px;
    background-color: var(--color-gray-black, #1a1d21);
    border-radius: 3px;
  }

  &__fill {
    position: absolute;
    inset: 0 auto 0 0;
    border-radius: 3px;
    opacity: 0.75;
  }

  &__marker {
    position: absolute;
    top: -2px;
    bottom: -2px;
    width: 2px;
    margin-left: -1px;
    background-color: var(--color-lifted, #eee);
  }

  &__range-ends {
    display: flex;
    justify-content: space-between;
    gap: 8px;
    font-size: 0.75rem;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }

  &__group--all &__group-title {
    color: var(--color-success, #5cb85c);
  }

  &__group--all &__fill {
    background-color: var(--color-success, #5cb85c);
  }

  &__group--some &__group-title {
    color: var(--color-warning, #fa6800);
  }

  &__group--some &__fill {
    background-color: var(--color-warning, #fa6800);
  }

  &__group--none &__group-title {
    color: var(--color-danger, #dc3545);
  }
}
</style>
