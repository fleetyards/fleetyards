import { describe, expect, it } from "vitest";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import type { SquadMemberLive } from "@/frontend/composables/useSquadLive";
import SquadMemberCard from "./index.vue";

const NOW = new Date("2026-12-18T21:38:40Z").getTime();

const member = (overrides: Partial<SquadMemberLive> = {}): SquadMemberLive => ({
  user: { id: "u-kaori", username: "Kaori_Vance" },
  status: {
    condition: "downed",
    since: "2026-12-18T21:37:58Z",
    health: { current: 8, max: 100 },
    oxygen: { current: 100, max: 100 },
    heartRate: 142,
    breathable: true,
    ship: null,
    location: { id: "station", displayName: "People's Service Station Delta" },
  },
  at: new Date(NOW - 1_000),
  ...overrides,
});

const mount = (props: { member: SquadMemberLive; now?: number }) =>
  mountWithDefaults(SquadMemberCard, { props: { now: NOW, ...props } });

describe("SquadMemberCard", () => {
  it("shows a downed member with how long they have been down", async () => {
    const wrapper = await mount({ member: member() });

    expect(wrapper.find('[data-test="squad-member-state"]').text()).toBe(
      "Downed",
    );
    expect(wrapper.text()).toContain("Health 8 · down 0:42");
    expect(wrapper.text()).toContain("People's Service Station Delta");
    expect(wrapper.find('[data-test="squad-member-ship"]').text()).toBe(
      "On foot",
    );
  });

  it("names the ship without its manufacturer code", async () => {
    const wrapper = await mount({
      member: member({
        status: {
          condition: "ok",
          health: { current: 92, max: 100 },
          ship: { className: "DRAK_Cutlass_Black", hull: 0.41, shields: 0 },
        },
      }),
    });

    expect(wrapper.find('[data-test="squad-member-ship"]').text()).toBe(
      "Cutlass Black",
    );
    expect(wrapper.text()).toContain("41 %");
  });

  it("keeps the last status of a member who went quiet", async () => {
    const wrapper = await mount({
      member: member({ at: new Date(NOW - 24_000) }),
    });

    expect(wrapper.find('[data-test="squad-member-state"]').text()).toBe(
      "No signal",
    );
    expect(wrapper.find('[data-test="squad-member-seen"]').text()).toBe(
      "24 s ago",
    );
    expect(wrapper.text()).toContain("Health 8 · last known");
  });

  it("says so when a member has not sent anything yet", async () => {
    const wrapper = await mount({ member: member({ status: null, at: null }) });

    expect(wrapper.find('[data-test="squad-member-seen"]').text()).toBe(
      "no status yet",
    );
    expect(wrapper.text()).toContain("Health –");
  });
});
