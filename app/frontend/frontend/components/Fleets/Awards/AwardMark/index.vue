<script lang="ts">
export default {
  name: "FleetAwardMark",
};
</script>

<script lang="ts" setup>
import AppIcon from "@/shared/components/AppIcon/index.vue";
import { AWARD_GLYPHS } from "@/shared/glyphs/awards";
import type { Icon } from "@/shared/components/DuotoneGlyph/glyph";
import type { FleetAwardKindEnum, MediaFile } from "@/services/fyApi";

// A fleet's award, a catalogue entry or a form being filled in.
type MarkedAward = {
  kind: FleetAwardKindEnum;
  symbol?: string | null;
  icon?: MediaFile | null;
  color?: string | null;
};

type Props = {
  award: MarkedAward;
  muted?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  muted: false,
});

// Used until a fleet picks a symbol of its own.
const KIND_SYMBOLS: Record<FleetAwardKindEnum, string> = {
  qualification: "badge-check",
  commendation: "medal",
  rank: "chevrons-up",
};

const upload = computed(() => props.award.icon?.smallUrl || undefined);

const icon = computed<Icon>(() => {
  const symbol = props.award.symbol || KIND_SYMBOLS[props.award.kind];

  return AWARD_GLYPHS[symbol] ?? `fa-duotone fa-${symbol}`;
});
</script>

<template>
  <span
    class="award-mark"
    :class="{ 'award-mark--muted': muted }"
    :style="award.color ? { color: award.color } : undefined"
  >
    <img v-if="upload" :src="upload" alt="" class="award-mark__upload" />
    <AppIcon v-else :icon="icon" />
  </span>
</template>

<style lang="scss" scoped>
.award-mark {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  line-height: 1;
  color: var(--color-primary);
}

.award-mark--muted {
  opacity: 0.45;
  filter: grayscale(1);
}

.award-mark__upload {
  width: 1.25em;
  height: 1.25em;
  object-fit: contain;
}
</style>
