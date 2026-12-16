import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { flushPromises, type VueWrapper } from "@vue/test-utils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import {
  FleetDiscordConnectionCodeEnum,
  type FilterOption,
  type Fleet,
  type FleetEventExtended,
  type FleetMember,
} from "@/services/fyApi";
import Component from "./signup.vue";

const mutateAsync = vi.fn();
let membership: FleetMember | undefined;

vi.mock("@/services/fyApi", async () => {
  const actual =
    await vi.importActual<Record<string, unknown>>("@/services/fyApi");

  return {
    ...actual,
    useUpdateFleetEvent: () => ({ mutateAsync }),
    useFleetMembership: () => ({ data: ref(membership) }),
    useFleetDiscordRoles: () => ({
      data: ref({
        code: FleetDiscordConnectionCodeEnum.OK,
        items: [{ id: "300000000000000001", name: "Pilots" }],
      }),
      isLoading: ref(false),
    }),
  };
});

let wrapper: VueWrapper | undefined;

beforeEach(() => {
  mutateAsync.mockReset().mockResolvedValue({});
  membership = {
    capabilities: { setEventDiscordPings: true },
  } as unknown as FleetMember;
});

afterEach(() => {
  wrapper?.unmount();
  wrapper = undefined;
});

const buildEvent = (attrs: Partial<FleetEventExtended> = {}) =>
  ({
    slug: "op",
    visibility: "members",
    fleetSquadrons: [],
    autoLockEnabled: true,
    autoLockMinutesBefore: 60,
    discordConfigured: true,
    discordPublishPing: "fleet",
    discordPublishPingRoleId: null,
    discordReminderPing: "fleet",
    discordReminderPingRoleId: null,
    teams: [],
    unassignedSignups: [],
    ...attrs,
  }) as unknown as FleetEventExtended;

const mount = async (event = buildEvent()) => {
  wrapper = await mountWithDefaults<typeof Component>(Component, {
    props: { fleet: { slug: "maru" } as Fleet, event },
  });
  await flushPromises();

  return wrapper;
};

type SelectProps = { name?: string; options?: FilterOption[] };

const picker = (subject: VueWrapper, name: string) =>
  subject
    .findAllComponents(BaseSelect)
    .find((select) => (select.props() as SelectProps).name === name);

const pick = async (subject: VueWrapper, name: string, value: unknown) => {
  picker(subject, name)!.vm.$emit("update:modelValue", value);
  await flushPromises();
};

const save = async (subject: VueWrapper) => {
  await subject.find("form").trigger("submit");
  await vi.waitFor(() => expect(mutateAsync).toHaveBeenCalled());

  return mutateAsync.mock.calls.at(-1)?.[0].data;
};

describe("FleetEventEditSignupPage Discord pings", () => {
  it("offers the fleet's default, another role or no ping", async () => {
    const subject = await mount();

    expect(
      (
        picker(subject, "discordPublishPing")!.props() as SelectProps
      ).options?.map((option) => option.value),
    ).toEqual(["fleet", "role", "off"]);
    expect(picker(subject, "discordPublishPingRoleId")).toBeUndefined();
  });

  it("asks for the role once another role is chosen, and saves it", async () => {
    const subject = await mount();

    await pick(subject, "discordPublishPing", "role");
    await pick(subject, "discordPublishPingRoleId", "300000000000000001");
    await pick(subject, "discordReminderPing", "off");

    expect(await save(subject)).toMatchObject({
      discordPublishPing: "role",
      discordPublishPingRoleId: "300000000000000001",
      discordReminderPing: "off",
      discordReminderPingRoleId: null,
    });
  });

  it("drops the role when the event goes back to the default", async () => {
    const subject = await mount(
      buildEvent({
        discordPublishPing: "role",
        discordPublishPingRoleId: "300000000000000001",
      } as Partial<FleetEventExtended>),
    );

    await pick(subject, "discordPublishPing", "fleet");

    expect(await save(subject)).toMatchObject({
      discordPublishPing: "fleet",
      discordPublishPingRoleId: null,
    });
  });

  it("is hidden from an editor who may not aim pings, and sends none", async () => {
    membership = { capabilities: {} } as unknown as FleetMember;
    const subject = await mount();

    expect(subject.find('[data-test="event-discord-pings"]').exists()).toBe(
      false,
    );
    const data = await save(subject);
    expect(data.discordPublishPing).toBeUndefined();
    expect(data.discordReminderPingRoleId).toBeUndefined();
  });

  it("is hidden while the fleet has no Discord server", async () => {
    const subject = await mount(buildEvent({ discordConfigured: false }));

    expect(subject.find('[data-test="event-discord-pings"]').exists()).toBe(
      false,
    );
  });
});
