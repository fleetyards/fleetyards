import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import type { AdminApiToken } from "@/services/fyAdminApi";
import Component from "./index.vue";

const mutateAsync = vi.fn();

vi.mock("@/services/fyAdminApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyAdminApi")>()),
  useRevokeApiToken: () => ({
    mutateAsync,
    isPending: { value: false },
  }),
}));

const token = (overrides: Partial<AdminApiToken> = {}): AdminApiToken => ({
  id: "8d0e3c7a-0000-4000-8000-000000000001",
  name: "Dashboard",
  tokenPrefix: "fya_abc123",
  resourceAccess: ["feedback"],
  accessLevel: "read",
  expiresAt: null,
  revokedAt: null,
  lastUsedAt: null,
  lastUsedIp: null,
  expired: false,
  revoked: false,
  createdAt: "2026-12-01T00:00:00Z",
  updatedAt: "2026-12-01T00:00:00Z",
  ...overrides,
});

beforeEach(() => {
  mutateAsync.mockReset();
  mutateAsync.mockResolvedValue({});
});

describe("AdminApiTokensList", () => {
  it("labels active, expired and revoked tokens", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        tokens: [
          token(),
          token({ id: "b", expired: true }),
          token({ id: "c", revoked: true }),
        ],
      },
    });

    const text = wrapper.text();
    expect(text).toContain("Active");
    expect(text).toContain("Expired");
    expect(text).toContain("Revoked");
  });

  it("revokes a token once confirmed", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { tokens: [token()] },
    });

    wrapper.findComponent({ name: "BtnConfirm" }).vm.$emit("confirm");
    await flushPromises();

    expect(mutateAsync).toHaveBeenCalledWith({
      id: "8d0e3c7a-0000-4000-8000-000000000001",
    });
  });

  it("keeps the token listed when revoking fails", async () => {
    mutateAsync.mockRejectedValueOnce(new Error("Network Error"));
    const wrapper = await mountWithDefaults(Component, {
      props: { tokens: [token()] },
    });

    wrapper.findComponent({ name: "BtnConfirm" }).vm.$emit("confirm");
    await flushPromises();

    expect(wrapper.text()).not.toContain("Token revoked.");
  });

  it("offers no revoke on a revoked token", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { tokens: [token({ revoked: true })] },
    });

    expect(wrapper.findComponent({ name: "BtnConfirm" }).exists()).toBe(false);
  });
});
