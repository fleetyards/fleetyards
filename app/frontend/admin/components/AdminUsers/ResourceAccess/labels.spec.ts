import { describe, expect, it } from "vitest";
import { AdminUserResourceAccessEnum } from "@/services/fyAdminApi";

type LabelsJSON = Record<
  string,
  {
    labels: {
      admin: { resourceAccess: { privileges: Record<string, string> } };
    };
  }
>;

const files = import.meta.glob<LabelsJSON>("@/translations/*/labels.json", {
  eager: true,
  import: "default",
});

const locales = Object.values(files).map((file) => {
  const [locale, messages] = Object.entries(file)[0];
  return {
    locale,
    privileges: messages.labels.admin.resourceAccess.privileges,
  };
});

describe("resource access privilege labels", () => {
  it("covers every locale", () => {
    expect(locales.length).toBeGreaterThan(1);
  });

  it.each(locales)("labels every privilege in $locale", ({ privileges }) => {
    const missing = Object.values(AdminUserResourceAccessEnum).filter(
      (privilege) => !privileges[privilege],
    );

    expect(missing).toEqual([]);
  });
});
