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

const mount = (props: {
  member: SquadMemberLive;
  now?: number;
  self?: boolean;
  ownShard?: string | null;
}) => mountWithDefaults(SquadMemberCard, { props: { now: NOW, ...props } });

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

  it("marks a ship under fire only while the member has a signal", async () => {
    const status = (underFire: boolean | null): SquadMemberLive["status"] => ({
      condition: "ok",
      ship: { className: "ANVL_Carrack", hull: 0.5, shields: 0.1, underFire },
    });
    const mark = '[data-test="squad-member-under-fire"]';

    const live = await mount({ member: member({ status: status(true) }) });
    expect(live.find(mark).text()).toBe("Under fire");

    const calm = await mount({ member: member({ status: status(null) }) });
    expect(calm.find(mark).exists()).toBe(false);

    const quiet = await mount({
      member: member({ status: status(true), at: new Date(NOW - 24_000) }),
    });
    expect(quiet.find(mark).exists()).toBe(false);
  });

  it("counts down a quantum jump while the member has a signal", async () => {
    const row = '[data-test="squad-member-quantum-travel"]';
    const travelling = (destination: string | null, at = NOW - 1_000) =>
      member({
        at: new Date(at),
        status: {
          condition: "ok",
          quantumTravel: {
            etaSeconds: 83.4,
            destination: destination
              ? { id: "x", displayName: destination }
              : null,
          },
        },
      });

    const shared = await mount({ member: travelling("Baijini Point") });
    expect(shared.find(row).text()).toContain("Baijini Point · 1:23");

    const unnamed = await mount({ member: travelling(null) });
    expect(unnamed.find("dd[title='1:23']").exists()).toBe(true);

    const quiet = await mount({
      member: travelling("Baijini Point", NOW - 24_000),
    });
    expect(quiet.find(row).exists()).toBe(false);

    const landed = await mount({ member: member() });
    expect(landed.find(row).exists()).toBe(false);
  });

  it("shows the path to the location when the overlay sends one", async () => {
    const location = '[data-test="squad-member-location"]';
    const withPath = await mount({
      member: member({
        status: {
          condition: "ok",
          location: {
            id: "Lorville",
            displayName: "Lorville",
            hierarchy: [
              { id: "Stanton", displayName: "Stanton" },
              { id: "Hurston", displayName: "Hurston" },
              { id: "Lorville", displayName: "Lorville" },
            ],
          },
        },
      }),
    });
    expect(withPath.find(location).text()).toBe("Lorville");
    expect(withPath.find(location).attributes("title")).toBe(
      "Stanton › Hurston › Lorville",
    );
    const system = '[data-test="squad-member-system"]';
    expect(withPath.find(system).find("dd").text()).toBe("Stanton");

    const placeOnly = await mount({ member: member() });
    expect(placeOnly.find(location).attributes("title")).toBe(
      "People's Service Station Delta",
    );
    expect(placeOnly.find(system).exists()).toBe(false);
  });

  it("says whether a member plays on the viewer's server", async () => {
    const row = '[data-test="squad-member-server"]';
    const on = (shard: string | null) =>
      member({ status: { condition: "ok", shard } });

    const mine = "pub_euw1b_1_110";

    const same = await mount({ member: on(mine), ownShard: mine });
    expect(same.find(row).text()).toContain("Yours");

    const other = await mount({ member: on("pub_use1b_1_20"), ownShard: mine });
    expect(other.find(row).text()).toContain("Another one");

    const unknown = await mount({ member: on(mine) });
    expect(unknown.find(row).exists()).toBe(false);

    const self = await mount({ member: on(mine), ownShard: mine, self: true });
    expect(self.find(row).exists()).toBe(false);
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
