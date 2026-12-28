<script lang="ts">
export default {
  name: "SquadMemberCard",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import { PanelTonesEnum } from "@/shared/components/base/Panel/types";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useI18n } from "@/shared/composables/useI18n";
import type { SquadMemberLive } from "@/frontend/composables/useSquadLive";
import {
  clock,
  countdown,
  fractionPercent,
  gaugePercent,
  locationPath,
  locationSystem,
  memberState,
  sameServer,
  secondsAgo,
  shipLabel,
} from "@/frontend/components/Squad/format";

type Props = {
  member: SquadMemberLive;
  now: number;
  self?: boolean;
  // The game server the viewer plays on, from their own status.
  ownShard?: string | null;
};

const props = withDefaults(defineProps<Props>(), {
  self: false,
  ownShard: null,
});

const { t } = useI18n();

const state = computed(() => memberState(props.member, props.now));

const status = computed(() => props.member.status);

const pill = computed(
  () =>
    ({
      ok: PillVariantsEnum.SUCCESS,
      downed: PillVariantsEnum.WARNING,
      dead: PillVariantsEnum.DANGER,
      unknown: PillVariantsEnum.NEUTRAL,
      noSignal: PillVariantsEnum.NEUTRAL,
    })[state.value],
);

const health = computed(() => gaugePercent(status.value?.health));

const healthNote = computed(() => {
  if (state.value === "noSignal" && status.value) {
    return t("squad.member.lastKnown");
  }

  const since = clock(status.value?.since, props.now);
  if (!since) return undefined;
  if (state.value === "downed") return t("squad.member.downFor", { since });
  if (state.value === "dead") return t("squad.member.deadFor", { since });

  return undefined;
});

const healthTone = computed(() => {
  if (state.value === "noSignal" || health.value === undefined) return "off";
  if (health.value > 60) return "ok";
  if (health.value > 30) return "warn";

  return "bad";
});

const dash = "–";

const percent = (value: number | undefined) =>
  value === undefined ? dash : `${value} %`;

const oxygen = computed(() => {
  const value = percent(gaugePercent(status.value?.oxygen));

  return status.value?.breathable === false
    ? `${value} · ${t("squad.member.eva")}`
    : value;
});

const pulse = computed(() =>
  status.value?.heartRate === null || status.value?.heartRate === undefined
    ? dash
    : String(status.value.heartRate),
);

const ship = computed(() => status.value?.ship);

// A last known value would read as live.
const underFire = computed(
  () => state.value !== "noSignal" && ship.value?.underFire === true,
);

const jump = computed(() => {
  const travel = status.value?.quantumTravel;
  if (state.value === "noSignal" || !travel) return undefined;

  const left = countdown(travel.etaSeconds, props.member.at, props.now);

  return (
    [travel.destination?.displayName, left].filter(Boolean).join(" · ") || dash
  );
});

const path = computed(() => locationPath(status.value?.location));

const system = computed(() => locationSystem(status.value?.location));

const server = computed(() => {
  if (props.self || state.value === "noSignal") return undefined;

  const same = sameServer(status.value, props.ownShard);
  if (same === undefined) return undefined;

  return same ? t("squad.member.sameServer") : t("squad.member.otherServer");
});

const seen = computed(() => {
  const seconds = secondsAgo(props.member.at, props.now);

  if (seconds === undefined) return t("squad.member.neverSeen");
  if (seconds < 2) return t("squad.member.seenNow");
  if (seconds < 60) return t("squad.member.seenSeconds", { count: seconds });

  return t("squad.member.seenMinutes", { count: Math.floor(seconds / 60) });
});
</script>

<template>
  <Panel
    class="squad-member"
    :class="{ 'squad-member--quiet': state === 'noSignal' }"
    :tone="
      state === 'downed' || state === 'dead'
        ? PanelTonesEnum.ERROR
        : PanelTonesEnum.NEUTRAL
    "
    :animated="state === 'downed'"
    :outer-spacing="false"
    fill-height
    :data-test="`squad-member-${member.user.username}`"
  >
    <PanelBody>
      <div class="squad-member__head">
        <span
          class="squad-member__dot"
          :class="`squad-member__dot--${state}`"
          aria-hidden="true"
        />
        <span class="squad-member__name" :title="member.user.username">
          {{ member.user.username }}
          <span v-if="self" class="squad-member__self">
            ({{ t("labels.user.you") }})
          </span>
        </span>
        <span class="squad-member__seen" data-test="squad-member-seen">
          {{ seen }}
        </span>
        <Pill :variant="pill" uppercase data-test="squad-member-state">
          {{ t(`squad.member.states.${state}`) }}
        </Pill>
      </div>

      <div
        class="squad-member__bar"
        role="img"
        :aria-label="
          health === undefined
            ? t('squad.member.healthUnknown')
            : t('squad.member.health', { value: health })
        "
      >
        <span class="squad-member__bar-label">
          {{
            health === undefined
              ? t("squad.member.healthUnknown")
              : t("squad.member.health", { value: health })
          }}<template v-if="healthNote"> · {{ healthNote }}</template>
        </span>
        <div
          class="squad-member__bar-fill"
          :class="`squad-member__bar-fill--${healthTone}`"
          :style="{ width: `${health ?? 0}%` }"
        />
      </div>

      <dl class="squad-member__vitals">
        <div>
          <dt>{{ t("squad.member.oxygen") }}</dt>
          <dd>{{ oxygen }}</dd>
        </div>
        <div>
          <dt>{{ t("squad.member.pulse") }}</dt>
          <dd>{{ pulse }}</dd>
        </div>
        <div>
          <dt>{{ t("squad.member.hull") }}</dt>
          <dd>{{ percent(fractionPercent(ship?.hull)) }}</dd>
        </div>
        <div>
          <dt>{{ t("squad.member.shields") }}</dt>
          <dd>{{ percent(fractionPercent(ship?.shields)) }}</dd>
        </div>
      </dl>

      <dl class="squad-member__aux">
        <div>
          <dt>{{ t("squad.member.ship") }}</dt>
          <dd data-test="squad-member-ship">
            <span
              v-if="underFire"
              class="squad-member__under-fire"
              data-test="squad-member-under-fire"
              >{{ t("squad.member.underFire") }}</span
            >
            {{ ship ? shipLabel(ship.className) : t("squad.member.onFoot") }}
          </dd>
        </div>
        <div>
          <dt>{{ t("squad.member.location") }}</dt>
          <dd :title="path" data-test="squad-member-location">
            {{ status?.location?.displayName || dash }}
          </dd>
        </div>
        <div v-if="system" data-test="squad-member-system">
          <dt>{{ t("squad.member.system") }}</dt>
          <dd :title="system">{{ system }}</dd>
        </div>
        <div v-if="server" data-test="squad-member-server">
          <dt>{{ t("squad.member.server") }}</dt>
          <dd>{{ server }}</dd>
        </div>
        <div v-if="jump" data-test="squad-member-quantum-travel">
          <dt>{{ t("squad.member.quantumTravel") }}</dt>
          <dd :title="jump">{{ jump }}</dd>
        </div>
      </dl>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
.squad-member--quiet {
  opacity: 0.6;
}

.squad-member__head {
  display: flex;
  align-items: center;
  gap: 8px;
  min-width: 0;
  margin-bottom: 12px;
}

.squad-member__dot {
  flex: none;
  width: 7px;
  height: 7px;
  border-radius: 9999px;
  --squad-dot: #{$gray-light};
  background-color: var(--squad-dot);
  box-shadow: 0 0 10px 1px color-mix(in srgb, var(--squad-dot) 55%, transparent);

  &--ok {
    --squad-dot: #{$success};
  }

  &--downed {
    --squad-dot: #{$warning};
  }

  &--dead {
    --squad-dot: #{$danger};
  }
}

.squad-member__name {
  flex: 1 1 auto;
  min-width: 0;
  overflow: hidden;
  color: var(--color-lifted, #eee);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.squad-member__self {
  color: var(--color-muted, #7a8288);
  font-weight: 400;
}

.squad-member__seen {
  flex: none;
  color: var(--color-text-dim, #959595);
  font-size: 0.75rem;
  white-space: nowrap;
}

.squad-member__bar {
  position: relative;
  height: 22px;
  margin-bottom: 10px;
  overflow: hidden;
  border-radius: 4px;
  background-color: rgba($gray-light, 0.2);
}

.squad-member__bar-label {
  position: absolute;
  top: 50%;
  left: 10px;
  z-index: 1;
  transform: translateY(-50%);
  color: #fff;
  font-size: 0.8125rem;
  white-space: nowrap;
}

.squad-member__bar-fill {
  height: 100%;
  transition: width 0.3s ease;

  &--ok {
    background-color: $success;
  }

  &--warn {
    background-color: $warning;
  }

  &--bad {
    background-color: $danger;
  }

  &--off {
    background-color: $gray-light;
  }
}

.squad-member__vitals {
  display: flex;
  flex-wrap: wrap;
  gap: 4px 16px;
  margin: 0;
  font-size: 0.8125rem;

  div {
    display: flex;
    gap: 6px;
  }
}

.squad-member__aux {
  margin: 8px 0 0;
  font-size: 0.8125rem;

  div {
    display: flex;
    justify-content: space-between;
    gap: 12px;
    margin-top: 4px;
  }

  dd {
    min-width: 0;
    overflow: hidden;
    text-align: right;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
}

.squad-member__under-fire {
  margin-right: 6px;
  color: $danger;
  font-weight: 600;
}

dt {
  flex: none;
  color: var(--color-text-dim, #959595);
}

dd {
  margin: 0;
  color: var(--color-lifted, #eee);
}
</style>
