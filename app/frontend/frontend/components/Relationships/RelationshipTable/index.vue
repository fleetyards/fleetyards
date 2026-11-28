<script lang="ts">
export default {
  name: "RelationshipsRelationshipTable",
};
</script>

<script lang="ts" setup>
import { FLEET_GLYPH } from "@/shared/glyphs/fleets";
import LocationName from "@/frontend/components/LocationName/index.vue";
import MemberLinks from "@/frontend/components/Fleets/MemberLinks/index.vue";
import RsiProfileLink from "@/shared/components/RsiProfileLink/index.vue";
import { handleVerifiedViaProfile } from "@/frontend/utils/rsiHandle";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import Avatar from "@/shared/components/Avatar/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import {
  BtnSizesEnum,
  BtnTonesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useMemberPresence } from "@/frontend/composables/useMemberPresence";
import type { RelationshipRow } from "@/frontend/components/Relationships/types";

type Props = {
  rows: RelationshipRow[];
  loading?: boolean;
  busy?: boolean;
  // Which of the two things the other party is. Only the placeholder icon
  // depends on it -- everything else about a row is the same either way.
  kind: "user" | "fleet";
};

const props = withDefaults(defineProps<Props>(), {
  loading: false,
  busy: false,
});

const emit = defineEmits<{
  accept: [RelationshipRow];
  decline: [RelationshipRow];
  ignore: [RelationshipRow];
  remove: [RelationshipRow];
}>();

const { t, l, timeDistance } = useI18n();

const { onlineFor, lastActiveAtFor } = useMemberPresence();

// A fleet is not online. `kind` is what tells the two apart, and the alliances
// view shares this table.
const rowOnline = (row: RelationshipRow) =>
  props.kind === "user" ? onlineFor(row) : undefined;

const columns = computed<BaseTableCol<RelationshipRow>[]>(() => {
  const person = props.kind === "user";

  return [
    { name: "label", label: t("labels.relationships.party"), flexGrow: 2 },
    ...(person
      ? [
          {
            name: "rsiHandle",
            label: t("labels.user.rsiHandle"),
            width: "15%",
            mobile: false,
          },
        ]
      : []),
    {
      name: "createdAt",
      label: t("labels.relationships.since"),
      width: "170px",
      mobile: false,
    },
    ...(person
      ? [
          {
            name: "lastActiveAt",
            label: t("labels.user.lastActiveAt"),
            width: "15%",
            mobile: false,
          },
          {
            name: "links",
            label: "",
            mobile: false,
            alignment: "right" as const,
          },
        ]
      : []),
    { name: "actions", label: "", width: "260px" },
  ];
});

// Only a request you were sent can be answered. A request you sent can be
// withdrawn, and an accepted relationship ended -- both of which the API serves
// from one DELETE, so both are one button here.
const canAnswer = (row: RelationshipRow) =>
  row.state === "pending" && row.direction === "incoming";

const canWithdraw = (row: RelationshipRow) =>
  row.state === "pending" && row.direction === "outgoing";

const canEnd = (row: RelationshipRow) => row.state === "accepted";

// The live presence map also knows people from shared fleets, so it would date
// a request the API deliberately says nothing about until it is accepted.
const lastActiveFor = (row: RelationshipRow) =>
  row.state === "accepted" ? lastActiveAtFor(row) : undefined;
</script>

<template>
  <BaseTable
    :records="rows"
    :columns="columns"
    primary-key="id"
    :loading="loading"
    :empty-visible="!loading && !rows.length"
  >
    <template #col-label="{ record }">
      <span class="relationship-party">
        <Avatar
          :avatar="(record as RelationshipRow).avatar?.smallUrl"
          size="small"
          :icon="kind === 'fleet' ? FLEET_GLYPH : 'fa-duotone fa-user'"
          :online="rowOnline(record as RelationshipRow)"
        />
        <span class="relationship-party__body">
          <RouterLink
            v-if="(record as RelationshipRow).to"
            :to="(record as RelationshipRow).to!"
            class="relationship-party__label"
            data-test="relationship-link"
          >
            {{ (record as RelationshipRow).label }}
          </RouterLink>
          <span v-else class="relationship-party__label">
            {{ (record as RelationshipRow).label }}
          </span>
          <span
            v-if="(record as RelationshipRow).secondaryLabel"
            class="relationship-party__secondary"
          >
            {{ (record as RelationshipRow).secondaryLabel }}
          </span>
          <LocationName
            v-if="
              (record as RelationshipRow).currentSystem ||
              (record as RelationshipRow).currentLocation
            "
            class="relationship-party__location"
            :text="(record as RelationshipRow).currentSystem"
            :linked="(record as RelationshipRow).currentLocation"
          />
        </span>
      </span>
    </template>

    <template #col-rsiHandle="{ record }">
      <RsiProfileLink
        v-if="(record as RelationshipRow).profile?.rsiHandle"
        :handle="(record as RelationshipRow).profile!.rsiHandle!"
        :citizenid-profile-url="
          (record as RelationshipRow).profile?.citizenidProfileUrl
        "
        :verified="
          handleVerifiedViaProfile((record as RelationshipRow).profile!)
        "
      />
    </template>

    <template #col-lastActiveAt="{ record }">
      <span
        v-if="lastActiveFor(record as RelationshipRow)"
        v-tooltip="l(lastActiveFor(record as RelationshipRow) as string)"
      >
        {{ timeDistance(lastActiveFor(record as RelationshipRow) as string) }}
      </span>
    </template>

    <template #col-links="{ record }">
      <MemberLinks
        v-if="(record as RelationshipRow).profile"
        :member="(record as RelationshipRow).profile!"
        :hangar="false"
      />
    </template>

    <template #col-createdAt="{ record }">
      {{ l((record as RelationshipRow).createdAt, "datetime.formats.short") }}
    </template>

    <template #col-actions="{ record }">
      <BtnGroup>
        <Btn
          v-if="canAnswer(record as RelationshipRow)"
          :size="BtnSizesEnum.SM"
          :disabled="busy"
          data-test="relationship-accept"
          @click="emit('accept', record as RelationshipRow)"
        >
          {{ t("actions.relationships.accept") }}
        </Btn>
        <Btn
          v-if="canAnswer(record as RelationshipRow)"
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :disabled="busy"
          data-test="relationship-decline"
          @click="emit('decline', record as RelationshipRow)"
        >
          {{ t("actions.relationships.decline") }}
        </Btn>
        <Btn
          v-if="canAnswer(record as RelationshipRow)"
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :disabled="busy"
          data-test="relationship-ignore"
          @click="emit('ignore', record as RelationshipRow)"
        >
          {{ t("actions.relationships.ignore") }}
        </Btn>
        <Btn
          v-if="
            canWithdraw(record as RelationshipRow) ||
            canEnd(record as RelationshipRow)
          "
          :size="BtnSizesEnum.SM"
          :tone="BtnTonesEnum.DANGER"
          :variant="BtnVariantsEnum.BARE"
          :disabled="busy"
          data-test="relationship-remove"
          @click="emit('remove', record as RelationshipRow)"
        >
          {{
            canWithdraw(record as RelationshipRow)
              ? t("actions.relationships.withdraw")
              : t("actions.relationships.end")
          }}
        </Btn>
      </BtnGroup>
    </template>
  </BaseTable>
</template>

<style lang="scss" scoped>
.relationship-party {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  min-width: 0;
}

.relationship-party__body {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.relationship-party__label {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.relationship-party__secondary,
.relationship-party__location {
  font-size: 0.75rem;
  color: var(--color-text-dim, #959595);
}
</style>
