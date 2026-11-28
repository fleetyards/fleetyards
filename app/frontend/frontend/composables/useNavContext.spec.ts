import { describe, expect, it } from "vitest";
import { isAccountRoute } from "./useNavContext";

describe("isAccountRoute", () => {
  it.each([
    "settings-profile",
    "friends",
    "friends-incoming",
    "notifications",
    "cart",
  ])("keeps the fleet on %s", (name) => {
    expect(isAccountRoute(name)).toBe(true);
  });

  it.each(["home", "hangar", "fleet-members-index"])(
    "leaves the fleet on %s",
    (name) => {
      expect(isAccountRoute(name)).toBe(false);
    },
  );
});
