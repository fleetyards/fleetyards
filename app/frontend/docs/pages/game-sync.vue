<script lang="ts">
export default {
  name: "GameSyncPage",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import BasePill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  HeadingLevelEnum,
  HeadingSizeEnum,
} from "@/shared/components/base/Heading/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";
import DocsEndpoint from "@/docs/components/Endpoint/index.vue";

const apiEndpoint = window.API_ENDPOINT;

const flow = [
  {
    key: "game",
    icon: "fa-duotone fa-gamepad-modern",
    title: "Star Citizen",
    text: "Writes what happens to its game log.",
  },
  {
    key: "client",
    icon: "fa-duotone fa-display",
    title: "Your client",
    text: "Reads the log on the player's PC and queues flights.",
  },
  {
    key: "api",
    icon: "fa-duotone fa-satellite-dish",
    title: "Game Sync API",
    text: "Matches ships and places, stores the batch.",
  },
  {
    key: "hangar",
    icon: "fa-duotone fa-warehouse",
    title: "The hangar",
    text: "Captain's log, ship locations, wallet and contract.",
  },
];

const scopes = [
  {
    name: "game:write",
    icon: "fa-duotone fa-pen-to-square",
    text: "Upload flights and where ships were left, erase what the sync stored, and read back where the player last got out.",
  },
  {
    name: "game:wallet",
    icon: "fa-duotone fa-wallet",
    text: "Store the aUEC balance with a batch and read it back.",
  },
  {
    name: "game:contract",
    icon: "fa-duotone fa-file-contract",
    text: "Store the contract the player tracks and read it back.",
  },
];

const requestExample = `curl -X POST ${apiEndpoint}/hangar/game-sync \\
  -H "Authorization: Bearer <access token>" \\
  -H "Content-Type: application/json" \\
  -d @batch.json`;

const bodyExample = `{
  "client": { "name": "my-overlay", "version": "1.2.0" },
  "gameVersion": "4.5.0.12345",
  "channel": "live",
  "sessions": [
    {
      "id": "9b2f6c1e-3f0a-4c55-9a4e-6f1d2b7c8e90",
      "className": "DRAK_Cutlass_Black",
      "crewRole": "pilot",
      "startedAt": "2026-12-04T18:00:00Z",
      "endedAt": "2026-12-04T19:38:00Z",
      "startLocation": {
        "id": "<game location id>",
        "displayName": "Lorville",
        "hierarchy": [{ "id": "<id>", "displayName": "Stanton" }]
      },
      "endLocation": { "id": "<id>", "displayName": "Port Tressler" },
      "leftAt": { "id": "<id>", "displayName": "Port Tressler" },
      "quantumJumps": [
        { "at": "2026-12-04T18:40:00Z", "destination": { "id": "<id>", "displayName": "ARC-L1" } }
      ]
    }
  ],
  "wallet": { "uecBalance": 1234567, "at": "2026-12-04T19:38:00Z" },
  "contract": {
    "contractId": "<id>",
    "title": "Deliver cargo",
    "objectivesCompleted": 2,
    "objectivesTotal": 5,
    "at": "2026-12-04T19:38:00Z"
  }
}`;

const responseExample = `{
  "sessions": [
    {
      "id": "9b2f6c1e-3f0a-4c55-9a4e-6f1d2b7c8e90",
      "outcome": "logged",
      "vehicleId": "<hangar ship id>",
      "logEntryId": "<log entry id>"
    }
  ],
  "results": [
    {
      "sessionId": "9b2f6c1e-3f0a-4c55-9a4e-6f1d2b7c8e90",
      "status": "logged",
      "vehicleId": "<hangar ship id>",
      "logEntryId": "<log entry id>",
      "candidates": []
    }
  ],
  "unmatchedLocations": [],
  "walletStored": true,
  "contractStored": true
}`;

interface Field {
  name: string;
  type: string;
  description: string;
  required?: boolean;
}

const batchFields: Field[] = [
  {
    name: "channel",
    type: "live · ptu · eptu",
    description:
      "The build the batch was read from, for every session that names none of its own. Test builds keep their own hangar: their flights are logged but hidden by default, and they never move a ship.",
  },
  {
    name: "sessions",
    type: "array, up to 100",
    description: "Flights, one per ship boarded.",
  },
  {
    name: "wallet",
    type: "object",
    description: "uecBalance and when it was read. Needs game:wallet.",
  },
  {
    name: "contract",
    type: "object or null",
    description:
      "The tracked contract. null clears it, leaving the key out keeps the stored one. Needs game:contract.",
  },
  {
    name: "gameVersion",
    type: "string",
    description:
      "The game build, kept with each logged flight that names none of its own.",
  },
  {
    name: "client",
    type: "object",
    description: "Your client's name and version, kept with each flight.",
  },
];

const sessionFields: Field[] = [
  {
    name: "id",
    type: "UUID",
    description:
      "Chosen by your client and stable for the flight. Sending it again returns the entry already logged instead of a second one.",
    required: true,
  },
  {
    name: "className",
    type: "string",
    description:
      "The game's class name for the ship, such as DRAK_Cutlass_Black.",
    required: true,
  },
  {
    name: "channel",
    type: "string",
    description:
      "The build this flight was read from, when one batch holds several. Required unless the batch names one. Any name other than live, ptu or eptu counts as a test build.",
  },
  {
    name: "gameVersion",
    type: "string",
    description: "The game build of this flight.",
  },
  {
    name: "startedAt",
    type: "date-time",
    description: "When the player boarded.",
    required: true,
  },
  {
    name: "endedAt",
    type: "date-time",
    description: "When the flight ended. Without it the ship is not moved.",
  },
  {
    name: "startLocation · endLocation",
    type: "location",
    description:
      "Where the flight started and ended: the game's id, display name and the place's hierarchy.",
  },
  {
    name: "leftAt",
    type: "location",
    description:
      "Where the ship was left, which becomes its location in the hangar. Without it, endLocation is used.",
  },
  {
    name: "quantumJumps",
    type: "array, up to 500",
    description: "Each jump's time and destination.",
  },
  {
    name: "vehicleType",
    type: "string",
    description: "Such as spaceship, ground or gravlev.",
  },
  {
    name: "crewRole",
    type: "string",
    description: "The player's seat, such as pilot.",
  },
  {
    name: "vehicleId",
    type: "UUID",
    description:
      "The hangar ship the player picked after an ambiguous outcome.",
  },
];

const fieldColumns: BaseTableCol<Field>[] = [
  { name: "name", label: "Field", width: "26%" },
  { name: "type", label: "Type", width: "18%" },
  { name: "description", label: "Description" },
];

interface Outcome {
  name: string;
  variant: `${PillVariantsEnum}`;
  meaning: string;
  next: string;
}

const outcomes: Outcome[] = [
  {
    name: "logged",
    variant: PillVariantsEnum.SUCCESS,
    meaning:
      "In the log of the ship in vehicleId, now or by an earlier upload.",
    next: "Drop it from your queue.",
  },
  {
    name: "ambiguous",
    variant: PillVariantsEnum.WARNING,
    meaning:
      "The hangar holds this model more than once. vehicleIds lists them.",
    next: "Ask the player which one and send the session again with vehicleId.",
  },
  {
    name: "not_in_hangar",
    variant: PillVariantsEnum.WARNING,
    meaning:
      "The ship is known (modelId) but not in the hangar. heldAsLoaner says when it is there as a loaner.",
    next: "Offer to add the ship, then send it again.",
  },
  {
    name: "unmatched",
    variant: PillVariantsEnum.NEUTRAL,
    meaning: "No ship is known by this class name.",
    next: "Keep it; it can match once the ship database knows it.",
  },
  {
    name: "invalid",
    variant: PillVariantsEnum.DANGER,
    meaning:
      "The id is not a UUID, no channel is given, or the session could not be stored.",
    next: "Fix the session; resending it unchanged gives the same answer.",
  },
];

const outcomeColumns: BaseTableCol<Outcome>[] = [
  { name: "name", label: "Outcome", width: "160px" },
  { name: "meaning", label: "Meaning" },
  { name: "next", label: "What to do", width: "30%" },
];

const rules = [
  {
    icon: "fa-duotone fa-arrows-rotate",
    title: "Safe to resend",
    text: "Every write is idempotent. Keep an offline queue and resend it until the API has answered for every session.",
  },
  {
    icon: "fa-duotone fa-clock-rotate-left",
    title: "Newest wins",
    text: "A wallet, contract or ship location older than the one stored is ignored, and a location the owner set by hand after the flight ended is kept.",
  },
  {
    icon: "fa-duotone fa-lock",
    title: "Private by default",
    text: "Logged flights are private. Owners can make single entries public from their Captain's log.",
  },
  {
    icon: "fa-duotone fa-gauge",
    title: "120 calls an hour",
    text: "Upload when a flight ends, and the wallet and contract at most every 15 minutes. Batch what queued up while offline.",
  },
];
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="Game Sync"
    lead="Turn what a desktop companion reads from Star Citizen into a living hangar: flights in each ship's Captain's log, where every ship was left, the player's aUEC and the contract they track."
  >
    <template #meta>
      <BasePill :variant="PillVariantsEnum.NEUTRAL">OAuth only</BasePill>
      <BasePill :variant="PillVariantsEnum.NEUTRAL">Idempotent</BasePill>
      <BasePill :variant="PillVariantsEnum.NEUTRAL">120 / hour</BasePill>
    </template>
  </PageHeader>

  <ol class="sync-flow" aria-label="How a flight reaches the hangar">
    <li v-for="(step, index) in flow" :key="step.key" class="sync-flow__step">
      <i :class="step.icon" class="sync-flow__icon" aria-hidden="true"></i>
      <div class="sync-flow__title">{{ step.title }}</div>
      <div class="sync-flow__text">{{ step.text }}</div>
      <i
        v-if="index < flow.length - 1"
        class="fa-light fa-chevron-right sync-flow__arrow"
        aria-hidden="true"
      ></i>
    </li>
  </ol>

  <SectionHeading
    title="Endpoints"
    lead="Uploading and erasing take an OAuth access token and refuse a browser session: the scopes are what the player agreed to share. Reading the game state and the starmap also works for the signed-in site."
  />
  <DocsEndpoint
    method="POST"
    path="/v1/hangar/game-sync"
    summary="Upload a batch"
    :scopes="['game:write']"
  />
  <DocsEndpoint
    method="DELETE"
    path="/v1/hangar/game-sync"
    summary="Erase everything the sync stored"
    :scopes="['game:write']"
  />
  <DocsEndpoint
    method="GET"
    path="/v1/hangar/game-state"
    summary="The stored wallet and contract"
    :scopes="['game:wallet', 'game:contract']"
  />
  <DocsEndpoint
    method="GET"
    path="/v1/hangar/starmap"
    summary="Where the ships are; with game:write, also where the player last got out"
    :scopes="['hangar', 'hangar:read']"
  />

  <SectionHeading
    title="Scopes"
    lead="Ask for game:write, and for the other two only if your client reads them. The batch quietly skips the wallet or the contract when the token lacks its scope; walletStored and contractStored say what was kept."
  />
  <div class="sync-cards">
    <Panel
      v-for="scope in scopes"
      :key="scope.name"
      variant="slim"
      :outer-spacing="false"
    >
      <PanelBody class="sync-cards__body">
        <i :class="scope.icon" class="sync-cards__icon" aria-hidden="true"></i>
        <code class="sync-cards__scope">{{ scope.name }}</code>
        <BaseText no-spacing muted>{{ scope.text }}</BaseText>
      </PanelBody>
    </Panel>
  </div>
  <BaseText muted class="sync-note">
    Desktop clients are public OAuth clients: they use PKCE and receive the code
    on a loopback redirect such as <code>http://127.0.0.1/callback</code>. The
    <router-link :to="{ name: 'api-auth-v1-guide' }">OAuth guide</router-link>
    covers the flow.
  </BaseText>

  <SectionHeading
    title="Upload a batch"
    lead="Send what queued up since the last upload. Every part is optional, so a batch can carry just a wallet or just a contract. Each flight needs a channel, its own or the batch's."
  />
  <CodeExample :code="requestExample" language="bash" />
  <CodeExample :code="bodyExample" language="json" title="batch.json" />

  <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" mt mb>
    The batch
  </Heading>
  <BaseTable
    :records="batchFields"
    :columns="fieldColumns"
    primary-key="name"
    data-test="game-sync-batch-fields"
  >
    <template #col-name="{ record }">
      <span class="sync-field">
        <code>{{ record.name }}</code>
        <BasePill v-if="record.required" :variant="PillVariantsEnum.NEUTRAL">
          required
        </BasePill>
      </span>
    </template>
  </BaseTable>

  <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" mt mb>
    A session
  </Heading>
  <BaseTable
    :records="sessionFields"
    :columns="fieldColumns"
    primary-key="name"
    data-test="game-sync-session-fields"
  >
    <template #col-name="{ record }">
      <span class="sync-field">
        <code>{{ record.name }}</code>
        <BasePill v-if="record.required" :variant="PillVariantsEnum.NEUTRAL">
          required
        </BasePill>
      </span>
    </template>
  </BaseTable>

  <SectionHeading
    title="Read the answer"
    lead="The response reports each session by the id you sent, and lists the places it could not match to the location database. results repeats the answers with names to show the player: the ships to pick from in candidates, and the matched model. Its status is the outcome in camelCase, such as notInHangar."
  />
  <CodeExample :code="responseExample" language="json" title="200 OK" />
  <BaseTable
    :records="outcomes"
    :columns="outcomeColumns"
    primary-key="name"
    data-test="game-sync-outcomes"
  >
    <template #col-name="{ record }">
      <BasePill :variant="record.variant">{{ record.name }}</BasePill>
    </template>
  </BaseTable>

  <SectionHeading title="Good to know" />
  <div class="sync-cards">
    <Panel
      v-for="rule in rules"
      :key="rule.title"
      variant="slim"
      :outer-spacing="false"
    >
      <PanelBody class="sync-cards__body">
        <i :class="rule.icon" class="sync-cards__icon" aria-hidden="true"></i>
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG" hero>
          {{ rule.title }}
        </Heading>
        <BaseText no-spacing muted>{{ rule.text }}</BaseText>
      </PanelBody>
    </Panel>
  </div>

  <SectionHeading
    title="Erasing"
    lead="DELETE removes every log entry the sync wrote, the stored wallet and contract, and the ship locations it set that the owner has not changed since. It answers 204. Offer it wherever the player disconnects your client."
  />

  <Panel variant="slim">
    <PanelBody class="sync-reference">
      <BaseText no-spacing muted>
        Every field with its exact type and limit is in the reference under the
        Hangar tag.
      </BaseText>
      <Btn :to="{ name: 'api-v1-schema' }">
        <span>Open the reference</span>
        <i class="fa-light fa-chevron-right" aria-hidden="true"></i>
      </Btn>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.sync-flow {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 190px), 1fr));
  gap: 1rem;
  margin: 0 0 1rem;
  padding: 0;
  list-style: none;
}

.sync-flow__step {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 0.375rem;
  padding: 1.25rem;
  background: var(--color-surface);
  border: 1px solid var(--color-edge);
  border-radius: 12px;

  &:last-child {
    border-color: var(--color-primary);
  }
}

.sync-flow__arrow {
  position: absolute;
  top: 50%;
  right: -0.75rem;
  z-index: 1;
  transform: translateY(-50%);
  font-size: 0.75rem;
  color: var(--color-text-dim);
}

.sync-flow__icon {
  font-size: 1.75rem;
  color: var(--color-primary);
  margin-bottom: 0.375rem;
}

.sync-flow__title {
  font-family: "Orbitron", sans-serif;
  font-size: 0.9375rem;
  color: var(--color-lifted);
}

.sync-flow__text {
  font-size: 13px;
  color: var(--color-text-dim);
}

.sync-cards {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 240px), 1fr));
  gap: 1.5rem;
  margin-bottom: 1rem;
}

.sync-cards__body {
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.sync-cards__icon {
  font-size: 1.5rem;
  color: var(--color-primary);
  margin-bottom: 0.25rem;
}

.sync-cards__scope,
.sync-field code,
.sync-note code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
}

.sync-cards__scope {
  font-weight: 700;
  font-size: 14px;
  color: var(--color-lifted);
}

.sync-note {
  max-width: 760px;
}

.sync-field {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem;

  code {
    font-weight: 600;
    color: var(--color-lifted);
  }
}

.sync-reference {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
}
</style>
