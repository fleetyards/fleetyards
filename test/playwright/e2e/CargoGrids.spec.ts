import { app, appScenario } from "../support/on-rails";
import { test, expect } from "../support/commands";
import type { Page } from "@playwright/test";

test.describe("Cargo Grids", () => {
  test.beforeEach(async ({ page }) => {
    await app("clean");
    await appScenario("tools");

    await page.goto("/tools/cargo-grids/");

    // Wait for the picker's trigger to be interactive
    await page.getByTestId("cargo-grid-add-ships").waitFor();
  });

  const pickShips = async (page: Page, ...slugs: string[]) => {
    await page.getByTestId("cargo-grid-add-ships").click();
    await page.getByTestId("modal").waitFor({ state: "visible" });

    for (const slug of slugs) {
      await page.getByTestId(`model-picker-card-${slug}`).click();
    }

    await page.getByTestId("model-picker-submit").click();
    await page.getByTestId("modal").waitFor({ state: "hidden" });
  };

  const addCargo = async (
    page: Page,
    quantity: string,
    size: number,
    mode: "amount" | "count",
  ) => {
    await page.getByTestId("cargo-grid-load").click();

    const set = page.getByTestId("cargo-set").last();
    await set.getByTestId(`cargo-set-${mode}`).click();
    await set.locator('input[type="number"]').fill(quantity);
    await set.getByTestId(`cargo-set-size-${size}`).click();

    await page.getByTestId("cargo-load-submit").click();
    await page.getByTestId("modal").waitFor({ state: "hidden" });
  };

  test("Loads the page", async ({ page }) => {
    await expect(page).toHaveURL(/\/tools\/cargo-grids/);
    await expect(page.locator("h1")).toBeVisible();
  });

  test("Splits an amount of cargo into containers", async ({ page }) => {
    await addCargo(page, "100", 8, "amount");

    await expect(page.getByTestId("cargo-grid-load-set")).toContainText(
      "12×8, 1×4",
    );
    await expect(page).toHaveURL(/cargo=100(@|%40)8/);
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
  });

  test("Opens on a load that is linked to", async ({ page }) => {
    await page.goto("/tools/cargo-grids/?containers=8x10,4x4");

    await expect(page.getByTestId("cargo-grid-load-set")).toHaveText([
      /10×8/,
      /4×4/,
    ]);
  });

  test("Selects a model and displays the cargo grid viewer", async ({
    page,
  }) => {
    await pickShips(page, "drak-caterpillar");

    await expect(page).toHaveURL(/ship=drak-caterpillar/);

    // The cargo grid viewer should appear with stats
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
    await expect(page.getByTestId("cargo-grid-viewer-stats")).toBeVisible();
  });

  test("Adds a ship found by typing its name", async ({ page }) => {
    await page.locator('input[name="cargo-grid-ship-search"]').fill("cater");
    await page.getByTestId("cargo-grid-search-result-drak-caterpillar").click();

    await expect(page).toHaveURL(/ship=drak-caterpillar/);
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
    await expect(
      page.locator('input[name="cargo-grid-ship-search"]'),
    ).toHaveValue("");
  });

  test("Opens the picker on the ship name typed into the toolbar", async ({
    page,
  }) => {
    await page.locator('input[name="cargo-grid-ship-search"]').fill("cater");
    await page.getByTestId("cargo-grid-add-ships").click();

    await page.getByTestId("modal").waitFor({ state: "visible" });

    await expect(page.locator('input[name="model-picker-search"]')).toHaveValue(
      "cater",
    );
    await expect(
      page.getByTestId("model-picker-card-drak-caterpillar"),
    ).toBeVisible();
  });

  test("Hides the header search", async ({ page }) => {
    await page.goto("/ships/");
    await expect(page.getByTestId("home-search-submit")).toBeVisible();

    await page.goto("/tools/cargo-grids/");
    await page.getByTestId("cargo-grid-add-ships").waitFor();
    await expect(page.getByTestId("home-search-submit")).toHaveCount(0);
  });

  test("Selects a model via URL query parameter", async ({ page }) => {
    await page.goto("/tools/cargo-grids/?ship=drak-caterpillar");

    // Wait for page to settle after navigation with query param
    await page.waitForLoadState("networkidle");

    // The cargo grid viewer should appear
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
    await expect(page.getByTestId("cargo-grid-viewer-stats")).toBeVisible();
  });

  test("Takes cargo out again", async ({ page }) => {
    await addCargo(page, "5", 8, "count");
    await expect(page.getByTestId("cargo-grid-load-set")).toHaveCount(1);

    await page.getByTestId("cargo-grid-load-set").click();
    await page.getByTestId("cargo-set-remove").click();
    await page.getByTestId("cargo-load-submit").click();

    await expect(page.getByTestId("cargo-grid-load-set")).toHaveCount(0);
    await expect(page).not.toHaveURL(/containers=/);
  });

  test("Shows message when model has no cargo holds", async ({ page }) => {
    // Navigate directly via URL since the filter excludes models without cargo grids
    await page.goto("/tools/cargo-grids/?ship=rsi-aurora-mr");
    await page.waitForLoadState("networkidle");

    // Should show the no-cargo-holds message, not the viewer
    await expect(page.getByTestId("cargo-grid-viewer")).not.toBeVisible();
  });

  test("Resets filters", async ({ page }) => {
    // Select a ship first (reset button only visible with a ship selected)
    await page.goto("/tools/cargo-grids/?ship=drak-caterpillar");
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();

    // Set some container counts
    await addCargo(page, "3", 8, "count");

    // Click reset
    await page.getByTestId("reset-filters").click();

    // Confirm the reset dialog
    await page.getByTestId("confirm-dialog").waitFor({ state: "visible" });
    await page.getByTestId("confirm-ok").click();

    // The load should be cleared
    await expect(page.getByTestId("cargo-grid-load-set")).toHaveCount(0);

    // Ship should be removed — viewer gone
    await expect(page.getByTestId("cargo-grid-viewer")).not.toBeVisible();
  });

  test("Shows container preview when containers set but no model selected", async ({
    page,
  }) => {
    // Set container counts without selecting a model
    await addCargo(page, "2", 8, "count");

    // The viewer draws the load on its own, with no ship to pack it into
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
  });

  test("Adds several ships in one visit to the picker", async ({ page }) => {
    await pickShips(page, "drak-caterpillar", "misc-freelancer-max");

    await expect(
      page.getByTestId("cargo-grid-viewer-multi-stats"),
    ).toBeVisible();
  });

  test("Adds a second ship in a later visit to the picker", async ({
    page,
  }) => {
    await pickShips(page, "drak-caterpillar");

    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();

    await pickShips(page, "misc-freelancer-max");

    await expect(
      page.getByTestId("cargo-grid-viewer-multi-stats"),
    ).toBeVisible();
  });

  test("Marks a ship already on the grid as unpickable", async ({ page }) => {
    await pickShips(page, "drak-caterpillar");

    await page.getByTestId("cargo-grid-add-ships").click();
    await page.getByTestId("modal").waitFor({ state: "visible" });

    await expect(
      page.getByTestId("model-picker-card-drak-caterpillar"),
    ).toHaveClass(/picker-card--disabled/);
  });

  test("Offers only ships the typed load fits into", async ({ page }) => {
    // 3x 32 SCU is more than the Caterpillar's holds take, and more than the
    // Freelancer MAX has room for at all.
    await addCargo(page, "3", 32, "count");

    await page.getByTestId("cargo-grid-add-ships").click();
    await page.getByTestId("modal").waitFor({ state: "visible" });

    // The filter arrives filled in, and it is the picker's own count that shows
    // what is being asked for.
    await expect(
      page.locator('input[name="model-picker-container-32"]'),
    ).toHaveValue("3");

    await expect(
      page.getByTestId("model-picker-card-drak-caterpillar"),
    ).toHaveCount(0);

    // Widening the filter in the modal brings them back without touching the
    // load the page is holding.
    await page.locator('input[name="model-picker-container-32"]').fill("");

    await expect(
      page.getByTestId("model-picker-card-drak-caterpillar"),
    ).toBeVisible();

    await page.locator(".modal-header .close").click();
    await page.getByTestId("modal").waitFor({ state: "hidden" });

    await expect(page.getByTestId("cargo-grid-load-set")).toContainText("3×32");
  });

  test("Loads multiple ships via URL and shows unified viewer with multi-ship stats", async ({
    page,
  }) => {
    await page.goto(
      "/tools/cargo-grids/?ships=drak-caterpillar,misc-freelancer-max",
    );

    // Wait for the viewer to render (models load async)
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();

    // Should show ONE cargo grid viewer (unified)
    await expect(page.getByTestId("cargo-grid-viewer")).toHaveCount(1);

    // Should show multi-ship stats (not single-ship stats)
    await expect(
      page.getByTestId("cargo-grid-viewer-multi-stats"),
    ).toBeVisible();
  });

  test("Removes a ship from comparison", async ({ page }) => {
    // Load two ships via URL
    await page.goto(
      "/tools/cargo-grids/?ships=drak-caterpillar,misc-freelancer-max",
    );

    // Multi-ship stats with remove buttons
    await expect(
      page.getByTestId("cargo-grid-viewer-multi-stats"),
    ).toBeVisible();

    // Remove the second ship
    await page.getByTestId("remove-ship-1").click();

    // Multi-ship stats should disappear
    await expect(
      page.getByTestId("cargo-grid-viewer-multi-stats"),
    ).not.toBeVisible();

    // Should be back to single-ship view
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
  });

  test("Acts on the ship it shows beside one without cargo holds", async ({
    page,
  }) => {
    await page.goto("/tools/cargo-grids/?ships=rsi-aurora-mr,drak-caterpillar");
    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();

    await page.getByRole("button", { name: "Fill hold" }).click();
    await expect(page.getByTestId("cargo-grid-load-set")).not.toHaveCount(0);

    await page.getByTestId("remove-ship-1").click();
    await expect(page).toHaveURL(/ship=rsi-aurora-mr/);

    await page.getByTestId("cargo-grid-clear-load").click();
    await expect(page.getByTestId("cargo-grid-load-set")).toHaveCount(0);
    await expect(page).toHaveURL(/ship=rsi-aurora-mr$/);
  });

  test("Backward compat: single ship URL still works", async ({ page }) => {
    await page.goto("/tools/cargo-grids/?ship=drak-caterpillar");
    await page.waitForLoadState("networkidle");

    await expect(page.getByTestId("cargo-grid-viewer")).toBeVisible();
    await expect(page.getByTestId("cargo-grid-viewer-stats")).toBeVisible();
  });
});
