import { describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

vi.mock("@/services/fyApi", async () => {
  const actual =
    await vi.importActual<Record<string, unknown>>("@/services/fyApi");

  const award = (id: string, kind: string, name: string, trackId?: string) => ({
    id,
    kind,
    name,
    symbol: null,
    color: null,
    icon: null,
    trackId: trackId ?? null,
  });

  return {
    ...actual,
    useFleetAwards: () => ({
      data: ref({
        items: [
          award("medal", "commendation", "Medal of Valor"),
          award("dropship", "qualification", "Dropship Pilot"),
          award("sergeant", "rank", "Sergeant", "marines"),
          award("eva", "qualification", "EVA Certified"),
          award("ace", "commendation", "Ace"),
        ],
      }),
    }),
    useFleetAwardTracks: () => ({
      data: ref({ items: [{ id: "marines", name: "Marines" }] }),
    }),
  };
});

const held = (awardId: string, expired = false) => ({
  id: `held-${awardId}`,
  awardId,
  expired,
  expiresAt: null,
});

describe("FleetMemberAwardBadges", () => {
  it("stacks up to the limit and counts the rest", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        fleetSlug: "demo",
        max: 3,
        awards: ["medal", "dropship", "sergeant", "eva", "ace"].map((id) =>
          held(id),
        ),
      },
    });

    expect(wrapper.findAll('[data-test^="member-award-"]')).toHaveLength(4);
    expect(wrapper.find(".member-award-badges__more").text()).toBe("+2");
  });

  it("lists every award, rank first with its track, for the tooltip", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        fleetSlug: "demo",
        awards: [held("medal"), held("sergeant"), held("dropship")],
      },
    });

    expect(
      wrapper
        .find('[data-test="member-award-badges"]')
        .attributes("aria-label"),
    ).toBe(
      "Sergeant · Marines, Dropship Pilot · Qualification, Medal of Valor · Commendation",
    );
  });
});
