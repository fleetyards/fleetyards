<script lang="ts">
export default {
  name: "MiningReachPage",
};
</script>

<script lang="ts" setup>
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

const category = ref<MiningCategoryEnum>(MiningCategoryEnum.SHIP);
const headSlug = ref<string>();
const moduleSlugs = ref<(string | undefined)[]>([]);
const resistance = ref(0);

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

// Opens on the head the most ships carry, so the page answers something
// before the reader has picked anything. A pick that is still on offer is
// kept, so a refetch of the catalogue does not undo the reader's loadout.
const pickDefaultHead = () => {
  if (heads.value.some((item) => item.slug === headSlug.value)) return;

  const mounted = [...heads.value].sort(
    (a, b) => b.models.length - a.models.length,
  );

  headSlug.value = mounted[0]?.slug;
};

watch(heads, pickDefaultHead, { immediate: true });

// Modules belong to the head they were picked for.
watch(headSlug, () => {
  moduleSlugs.value = [];
});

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

const ROCK_FILTERS = [
  "any",
  CrackVerdict.ALL,
  CrackVerdict.SOME,
  CrackVerdict.NONE,
] as const;

type RockFilter = (typeof ROCK_FILTERS)[number];

const rockFilter = ref<RockFilter>("any");

const shownRocks = computed(() =>
  rockFilter.value === "any"
    ? verdicts.value
    : verdicts.value.filter(({ verdict }) => verdict === rockFilter.value),
);

const sizeUnknown = computed(() =>
  verdicts.value.some(({ verdict }) => verdict === CrackVerdict.UNKNOWN),
);

const clampResistance = (value: number | string | undefined) => {
  const number = Number(value);

  resistance.value = Number.isFinite(number)
    ? Math.min(100, Math.max(0, number))
    : 0;
};

const resistanceMarks = (value: number) =>
  value % 25 === 0 ? { label: `${value}%` } : false;
</script>

<template>
  <Heading>{{ t("headlines.tools.miningReach") }}</Heading>
  <p class="mining-reach__intro">{{ t("labels.miningReach.intro") }}</p>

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
                <div v-if="head" class="mining-reach__tiles">
                  <div class="mining-reach__tile">
                    <span class="mining-reach__micro">
                      {{ t("labels.miningReach.headPower") }}
                    </span>
                    <span class="mining-reach__value">
                      {{ amount(head.fracturePower) }}
                    </span>
                  </div>
                  <div
                    v-if="head.resistanceModifier != null"
                    class="mining-reach__tile"
                  >
                    <span class="mining-reach__micro">
                      {{ t("labels.miningReach.headResistance") }}
                    </span>
                    <span class="mining-reach__value">
                      {{ signed(head.resistanceModifier) }}
                    </span>
                  </div>
                  <div v-if="head.moduleSlots" class="mining-reach__tile">
                    <span class="mining-reach__micro">
                      {{ t("labels.miningReach.headSlots") }}
                    </span>
                    <span class="mining-reach__value">
                      {{ head.moduleSlots }}
                    </span>
                  </div>
                </div>
              </div>

              <div v-if="head?.moduleSlots" class="mining-reach__slots">
                <span class="mining-reach__micro">
                  {{ t("labels.miningReach.moduleSlots") }}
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
                <div class="mining-reach__tiles mining-reach__tiles--two">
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
                      {{ t("labels.miningReach.resistanceFactor") }}
                    </span>
                    <span
                      class="mining-reach__value"
                      data-test="mining-reach-factor"
                    >
                      ×{{ amount(factor) }}
                    </span>
                  </div>
                </div>
              </div>

              <div class="mining-reach__toolbar">
                <BtnGroup
                  segmented
                  :aria-label="t('labels.miningReach.showRocks')"
                >
                  <Btn
                    v-for="value in ROCK_FILTERS"
                    :key="value"
                    :active="rockFilter === value"
                    :data-test="`mining-reach-filter-${value}`"
                    @click="rockFilter = value"
                  >
                    {{ t(`labels.miningReach.filters.${value}`) }}
                  </Btn>
                </BtnGroup>
                <span class="mining-reach__legend">
                  <span class="mining-reach__legend-mark" aria-hidden="true" />
                  {{ t("labels.miningReach.reachLegend") }}
                </span>
              </div>

              <ul class="mining-reach__rocks">
                <li
                  v-for="(
                    { rock, verdict, scu, massMin, massMax, share }, index
                  ) in shownRocks"
                  :key="`${rock.name}-${rock.setting}-${index}`"
                  class="mining-reach__rock"
                  :class="`mining-reach__rock--${verdict}`"
                  data-test="mining-reach-rock"
                >
                  <div class="mining-reach__rock-title">
                    <span class="mining-reach__rock-name">{{ rock.name }}</span>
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
                        v-if="verdict === CrackVerdict.SOME"
                        class="mining-reach__marker"
                        :style="{ left: `${share}%` }"
                      />
                    </div>
                    <div class="mining-reach__range-ends">
                      <span>{{ massMin }}</span>
                      <span>{{ massMax }}</span>
                    </div>
                  </div>
                  <span v-else class="mining-reach__range" />
                  <span
                    class="mining-reach__verdict"
                    :data-test="`mining-reach-verdict-${verdict}`"
                  >
                    {{ t(`labels.miningReach.verdicts.${verdict}`) }}
                  </span>
                </li>
              </ul>
              <p
                v-if="!shownRocks.length"
                class="mining-reach__hint"
                data-test="mining-reach-no-rocks"
              >
                {{ t("labels.miningReach.noRocks") }}
              </p>
              <p v-if="sizeUnknown" class="mining-reach__hint">
                {{ t("labels.miningReach.unknownHint") }}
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
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 8px;

    &--two {
      flex: 1 1 260px;
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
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

  &__toolbar {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 12px;
  }

  &__legend {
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
    grid-template-columns: minmax(150px, 1.2fr) minmax(180px, 2fr) auto;
    align-items: center;
    gap: 6px 20px;
    padding: 10px 14px;
    background-color: var(--color-control, rgb(39 43 48 / 0.9));
    border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
    border-radius: var(--radius-surface-slim, 12px);

    @media (width <= 575.98px) {
      grid-template-columns: minmax(0, 1fr) auto;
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

    @media (width <= 575.98px) {
      grid-column: 1 / -1;
      grid-row: 2;
    }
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

  &__verdict {
    justify-self: end;
    font-size: 0.75rem;
    font-weight: 600;
    white-space: nowrap;
    color: var(--color-text-dim, #959595);
  }

  &__rock--all &__verdict {
    color: var(--color-success, #5cb85c);
  }

  &__rock--all &__fill {
    background-color: var(--color-success, #5cb85c);
  }

  &__rock--some &__verdict {
    color: var(--color-warning, #fa6800);
  }

  &__rock--some &__fill {
    background-color: var(--color-warning, #fa6800);
  }

  &__rock--none &__verdict {
    color: var(--color-danger, #dc3545);
  }
}
</style>
