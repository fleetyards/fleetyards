import { beforeEach, describe, expect, it, vi } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { usePresence } from "@/shared/composables/usePresence";
import type { RelationshipRow } from "@/frontend/components/Relationships/types";

vi.mock("@/frontend/composables/useFeatures", () => ({
  useFeatures: () => ({ isFeatureEnabled: () => true }),
}));

vi.mock("@/shared/composables/useMobile", async () => {
  const { ref } = await import("vue");
  return { useMobile: () => ref(false) };
});

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => key,
    l: (value: string) => value,
    timeDistance: (value: string) => value,
  }),
}));

import Component from "./index.vue";

const USER = "11111111-1111-1111-1111-111111111111";

const friendRow = {
  id: "row-1",
  handle: "gustav",
  label: "gustav",
  userId: USER,
  online: true,
  state: "accepted",
  direction: "incoming",
  createdAt: "2026-09-20T10:00:00Z",
} as RelationshipRow;

const allyRow = {
  id: "row-2",
  handle: "acme",
  label: "ACME",
  state: "accepted",
  direction: "incoming",
  createdAt: "2026-09-20T10:00:00Z",
} as RelationshipRow;

beforeEach(() => {
  usePresence().resetPresence();
});

describe("RelationshipTable", () => {
  it("draws a dot for a friend", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [friendRow], kind: "user" },
    });

    expect(wrapper.find(".presence-dot").exists()).toBe(true);
  });

  it("says where a friend is in the game, linked to the place", async () => {
    const router = createRouter({
      history: createWebHashHistory(),
      routes: [
        { path: "/", name: "home", component: { template: "<div />" } },
        {
          path: "/locations/:slug",
          name: "location",
          component: { template: "<div />" },
        },
      ],
    });
    await router.push({ name: "home" });
    await router.isReady();

    const wrapper = await mountWithDefaults(Component, {
      props: {
        rows: [
          {
            ...friendRow,
            currentSystem: "Lorville",
            currentLocation: { slug: "lorville", name: "Lorville" },
          },
        ],
        kind: "user",
      },
      plugins: [router],
    });

    expect(
      wrapper.get(".relationship-party__location a").attributes("href"),
    ).toContain("/locations/lorville");
  });

  it("links a row that names a page to it", async () => {
    const router = createRouter({
      history: createWebHashHistory(),
      routes: [
        { path: "/", name: "home", component: { template: "<div />" } },
        {
          path: "/hangar/:username",
          name: "hangar-public",
          component: { template: "<div />" },
        },
      ],
    });
    await router.push({ name: "home" });
    await router.isReady();

    const wrapper = await mountWithDefaults(Component, {
      props: {
        rows: [
          {
            ...friendRow,
            to: { name: "hangar-public", params: { username: "gustav" } },
          },
        ],
        kind: "user",
      },
      plugins: [router],
    });

    expect(
      wrapper.get('[data-test="relationship-link"]').attributes("href"),
    ).toContain("/hangar/gustav");
  });

  it("shows a friend's RSI handle, display name and profile links", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        rows: [
          {
            ...friendRow,
            label: "Gustav the Great",
            secondaryLabel: "gustav",
            profile: {
              username: "gustav",
              rsiHandle: "gustav_rsi",
              youtube: "youtube.com/@gustav",
            },
          },
        ],
        kind: "user",
      },
    });

    expect(wrapper.text()).toContain("Gustav the Great");
    expect(wrapper.get(".relationship-party__secondary").text()).toBe("gustav");
    expect(wrapper.text()).toContain("gustav_rsi");
    expect(wrapper.find(".member-links .fa-youtube").exists()).toBe(true);
  });

  it("leaves the hangar to the name rather than a second link", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        rows: [{ ...friendRow, profile: { username: "gustav" } }],
        kind: "user",
      },
    });

    expect(
      wrapper.find('.member-links a[href="/hangar/gustav"]').exists(),
    ).toBe(false);
  });

  it("dates only an accepted friend, whatever the live map knows", async () => {
    usePresence().applyPresence({
      userId: USER,
      online: false,
      lastActiveAt: "2026-11-28T09:00:00Z",
    });

    const wrapper = await mountWithDefaults(Component, {
      props: {
        rows: [
          friendRow,
          {
            ...friendRow,
            id: "row-3",
            state: "pending",
            direction: "outgoing",
          } as RelationshipRow,
        ],
        kind: "user",
      },
    });

    expect(wrapper.text().match(/2026-11-28T09:00:00Z/g)).toHaveLength(1);
  });

  it("gives a fleet no profile columns", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [allyRow], kind: "fleet" },
    });

    expect(wrapper.find(".member-links").exists()).toBe(false);
    expect(wrapper.text()).not.toContain("labels.user.rsiHandle");
  });

  it("leaves a row without a page unlinked", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [allyRow], kind: "fleet" },
    });

    expect(wrapper.find('[data-test="relationship-link"]').exists()).toBe(
      false,
    );
    expect(wrapper.text()).toContain("ACME");
  });

  it("draws no dot on the alliances view, which shares this table", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [{ ...friendRow, ...allyRow }], kind: "fleet" },
    });

    expect(wrapper.find(".presence-dot").exists()).toBe(false);
  });

  it("falls back to the fleet glyph for an ally without a logo", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [allyRow], kind: "fleet" },
    });

    expect(wrapper.find(".no-avatar .duotone-glyph").exists()).toBe(true);
  });

  it("draws no dot for a row the API answered nothing for", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [allyRow], kind: "user" },
    });

    expect(wrapper.find(".presence-dot").exists()).toBe(false);
  });

  it("greys the dot when a transition says the friend left", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { rows: [friendRow], kind: "user" },
    });

    expect(wrapper.find(".presence-dot-online").exists()).toBe(true);

    usePresence().applyPresence({ userId: USER, online: false });
    await wrapper.vm.$nextTick();

    expect(wrapper.find(".presence-dot-offline").exists()).toBe(true);
  });
});
