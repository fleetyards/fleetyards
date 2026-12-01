import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import { defineRule } from "vee-validate";
import { max, required } from "@vee-validate/rules";
import Component from "./index.vue";

const mutateAsync = vi.fn();

vi.mock("@/services/fyAdminApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyAdminApi")>()),
  useCreateApiToken: () => ({
    mutateAsync,
    isPending: { value: false },
  }),
}));

// The real picker loads the privilege catalogue; the form only cares about
// what it is limited to and the picks it hands back.
vi.mock("@/admin/components/AdminUsers/ResourceAccess/index.vue", () => ({
  default: {
    name: "AdminUsersResourceAccess",
    props: ["modelValue", "available"],
    emits: ["update:modelValue"],
    render: () => null,
  },
}));

beforeAll(() => {
  defineRule("required", required);
  defineRule("max", max);
});

const created = {
  token: { id: "8d0e3c7a-0000-4000-8000-000000000001" },
  secret: "fya_secret",
};

beforeEach(() => {
  mutateAsync.mockReset();
  mutateAsync.mockResolvedValue(created);
});

const mountForm = (superAdmin = false) =>
  mountWithDefaults(Component, {
    initialState: {
      session: {
        currentUser: {
          id: "admin",
          username: "admin",
          superAdmin,
          resourceAccess: ["feedback", "users"],
        },
      },
    },
  });

// vee-validate settles a submit over several ticks, not one microtask flush.
const submit = async (wrapper: Awaited<ReturnType<typeof mountForm>>) => {
  await wrapper.find("form#admin-api-token-form").trigger("submit");
  await flushPromises();
  await new Promise((resolve) => setTimeout(resolve, 20));
  await flushPromises();
};

const fill = async (
  wrapper: Awaited<ReturnType<typeof mountForm>>,
  resources: string[] = ["feedback"],
) => {
  await wrapper.find('input[name="name"]').setValue("Dashboard");
  wrapper
    .findComponent({ name: "AdminUsersResourceAccess" })
    .vm.$emit("update:modelValue", resources);
  await flushPromises();
};

describe("AdminApiTokensForm", () => {
  it("offers only the privileges the admin holds", async () => {
    const wrapper = await mountForm();

    expect(
      wrapper
        .findComponent({ name: "AdminUsersResourceAccess" })
        .props("available"),
    ).toEqual(expect.arrayContaining(["feedback", "users"]));
  });

  it("offers a super admin every privilege a token can use", async () => {
    const wrapper = await mountForm(true);

    const available = wrapper
      .findComponent({ name: "AdminUsersResourceAccess" })
      .props("available");
    expect(available).toContain("workers");
    expect(available).not.toContain("admins");
    expect(available).not.toContain("oauth_applications");
  });

  it("shows the server's reason a resource was refused", async () => {
    mutateAsync.mockRejectedValueOnce(
      Object.assign(new Error("Request failed"), {
        isAxiosError: true,
        response: {
          data: {
            code: "api_tokens.create",
            message: "API token could not be created.",
            errors: [
              {
                attribute: "resourceAccess",
                messages: [
                  {
                    code: "not_held",
                    message: "lists privileges you do not hold: users",
                  },
                ],
              },
            ],
          },
        },
      }),
    );
    const wrapper = await mountForm();
    await fill(wrapper, ["users"]);

    await submit(wrapper);

    expect(wrapper.text()).toContain("lists privileges you do not hold: users");
    expect(wrapper.emitted("created")).toBeUndefined();
  });

  it("creates a read-only token for 90 days by default", async () => {
    const wrapper = await mountForm();
    await fill(wrapper);

    await submit(wrapper);

    expect(mutateAsync).toHaveBeenCalledWith({
      data: {
        name: "Dashboard",
        resourceAccess: ["feedback"],
        accessLevel: "read",
        expiresInDays: 90,
      },
    });
    expect(wrapper.emitted("created")?.[0]?.[0]).toEqual(created);
  });

  it("sends no expiry as null and warns about it", async () => {
    const wrapper = await mountForm();
    await fill(wrapper);

    await wrapper.find('input[type="radio"][value="none"]').setValue(true);
    await wrapper
      .find('input[type="radio"][value="read_write"]')
      .setValue(true);
    await flushPromises();

    expect(wrapper.text()).toContain(
      "A token without expiry stays valid until it is revoked.",
    );

    await submit(wrapper);

    expect(mutateAsync).toHaveBeenCalledWith({
      data: expect.objectContaining({
        accessLevel: "read_write",
        expiresInDays: null,
      }),
    });
  });

  it("does not submit without a resource", async () => {
    const wrapper = await mountForm();
    await fill(wrapper, []);

    await submit(wrapper);

    expect(mutateAsync).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain("Pick at least one resource.");
  });
});
