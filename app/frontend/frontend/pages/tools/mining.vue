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
import RockSize from "@/frontend/components/Ores/RockSize/index.vue";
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
const { amount, mass } = useOreFigures();

const CATEGORIES = Object.values(MiningCategoryEnum);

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
    label: head.models.length
      ? `${head.name} (${head.models.join(", ")})`
      : head.name,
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

const verdicts = computed(() =>
  rocks.value.map((rock) => ({
    rock,
    verdict: crackVerdict(
      rock,
      rock.decayPerMass == null
        ? undefined
        : maxMass(
            power.value,
            factor.value,
            resistance.value / 100,
            rock.decayPerMass,
          ),
    ),
  })),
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
</script>

<template>
  <Heading>{{ t("headlines.tools.miningReach") }}</Heading>
  <p class="mining-reach__intro">{{ t("labels.miningReach.intro") }}</p>

  <AsyncData :async-status="asyncStatus">
    <template #resolved>
      <div class="mining-reach__filter">
        <BtnGroup segmented :aria-label="t('labels.ore.category')">
          <Btn
            v-for="value in CATEGORIES"
            :key="value"
            :active="category === value"
            :data-test="`mining-reach-category-${value}`"
            @click="category = value"
          >
            {{ t(`labels.ore.categories.${value}`) }}
          </Btn>
        </BtnGroup>
      </div>

      <div class="row">
        <div class="col-12 col-lg-5">
          <Panel>
            <PanelHeading :level="HeadingLevelEnum.H2">
              {{ t("labels.miningReach.loadout") }}
            </PanelHeading>
            <PanelBody class="mining-reach__loadout">
              <Select
                v-model="headSlug"
                name="head"
                :options="headOptions"
                :label="t('labels.miningReach.head')"
                :nullable="false"
                data-test="mining-reach-head"
              />

              <Select
                v-for="index in head?.moduleSlots || 0"
                :key="`${headSlug}-${index}`"
                :name="`module-${index}`"
                :model-value="moduleSlugs[index - 1]"
                :options="moduleOptions"
                :label="t('labels.miningReach.module', { number: index })"
                :data-test="`mining-reach-module-${index}`"
                @update:model-value="setModule(index - 1, $event as string)"
              />

              <div class="mining-reach__resistance">
                <span class="mining-reach__label">
                  {{ t("labels.miningReach.resistance") }}
                </span>
                <FormInput
                  :model-value="resistance"
                  name="resistance"
                  :type="InputTypesEnum.NUMBER"
                  :alignment="InputAlignmentsEnum.RIGHT"
                  suffix="%"
                  no-label
                  data-test="mining-reach-resistance"
                  @update:model-value="clampResistance"
                />
                <Slider
                  v-model="resistance"
                  :min="0"
                  :max="100"
                  :label="t('labels.miningReach.resistance')"
                />
                <p class="mining-reach__hint">
                  {{ t("labels.miningReach.resistanceHint") }}
                </p>
              </div>
            </PanelBody>
          </Panel>
        </div>

        <div class="col-12 col-lg-7">
          <Panel>
            <PanelHeading :level="HeadingLevelEnum.H2">
              {{ t("labels.miningReach.result") }}
            </PanelHeading>
            <PanelBody>
              <p class="mining-reach__reach" data-test="mining-reach-result">
                <template v-if="reach != null">
                  {{ mass(reach) }}
                </template>
                <template v-else>–</template>
              </p>
              <p class="mining-reach__explain">
                {{
                  t("labels.miningReach.explain", {
                    power: amount(power),
                    factor: amount(factor),
                  })
                }}
              </p>

              <ul class="mining-reach__rocks">
                <li
                  v-for="({ rock, verdict }, index) in verdicts"
                  :key="`${rock.name}-${rock.setting}-${index}`"
                  class="mining-reach__rock"
                  :class="`mining-reach__rock--${verdict}`"
                  data-test="mining-reach-rock"
                >
                  <span class="mining-reach__rock-name">
                    {{ rock.name }}
                    <span v-if="rock.setting" class="mining-reach__setting">
                      {{ t(`labels.ore.settings.${rock.setting}`) }}
                    </span>
                  </span>
                  <span
                    class="mining-reach__verdict"
                    :data-test="`mining-reach-verdict-${verdict}`"
                  >
                    {{ t(`labels.miningReach.verdicts.${verdict}`) }}
                  </span>
                  <RockSize
                    class="mining-reach__size"
                    :scu-min="rock.scuMin"
                    :scu-max="rock.scuMax"
                    :mass-min="rock.massMin"
                    :mass-max="rock.massMax"
                  />
                </li>
              </ul>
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
  &__intro {
    max-width: 72ch;
    color: var(--color-text-dim, #959595);
  }

  &__filter {
    display: flex;
    flex-wrap: wrap;
    margin-bottom: 16px;
  }

  &__loadout {
    display: flex;
    flex-direction: column;
    gap: 12px;
  }

  &__resistance {
    display: flex;
    flex-direction: column;
    gap: 8px;
  }

  &__label {
    font-size: 0.8125rem;
    font-weight: 600;
    color: var(--color-text, #c8c8c8);
  }

  &__hint {
    margin: 0;
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__reach {
    margin: 0;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 1.75rem;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-bright, #fff);
  }

  &__explain {
    margin: 4px 0 16px;
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__rocks {
    display: flex;
    flex-direction: column;
    gap: 8px;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  &__rock {
    display: grid;
    grid-template-columns: 1fr auto;
    gap: 4px 8px;
    padding: 8px 12px;
    background-color: var(--color-surface-raised, rgb(33 37 41 / 0.6));
    border: 1px solid var(--color-edge-faint, rgb(122 130 136 / 0.16));
    border-radius: 6px;
  }

  &__rock-name {
    font-size: 0.8125rem;
    font-weight: 600;
    color: var(--color-text, #c8c8c8);
  }

  &__setting {
    margin-left: 4px;
    font-weight: 400;
    color: var(--color-text-dim, #959595);
  }

  &__verdict {
    font-size: 0.75rem;
    font-weight: 600;
    color: var(--color-text-dim, #959595);
  }

  &__rock--all &__verdict {
    color: var(--color-success, #5cb85c);
  }

  &__rock--some &__verdict {
    color: var(--color-warning, #f0ad4e);
  }

  &__rock--none &__verdict {
    color: var(--color-danger, #d9534f);
  }

  &__size {
    grid-column: 1 / -1;
  }
}
</style>
