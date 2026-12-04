import type { Page } from "@playwright/test";
import { test, expect } from "../support/commands";
import { app, appScenario } from "../support/on-rails";

const login = async (page: Page, username: string) => {
  await page.goto("/login/");

  await page.locator("input[name='login']").fill(username);
  await page.locator("input[name='password']").fill("password");

  const sessionCreated = page.waitForResponse(
    (response) =>
      response.url().includes("/api/v1/sessions") &&
      response.request().method() === "POST",
  );

  await page.getByTestId("submit-login").click();

  await sessionCreated;

  await expect(page).not.toHaveURL(/\/login/);
};

test.describe("Fleet Task Forces", () => {
  test.beforeEach(async () => {
    await app("clean");
    await appScenario("fleet_task_forces");
  });

  test("an officer creates a Task Force", async ({ page }) => {
    await login(page, "fieldofficer");

    await page.goto("/fleets/mercguild/task-forces/");

    await page.getByTestId("create-task-force").click();
    await page.getByTestId("input-name").fill("Levski Vanguard");

    const created = page.waitForResponse(
      (response) =>
        response.url().includes("/task-forces") &&
        response.request().method() === "POST",
    );
    await page.getByTestId("task-force-save").click();

    expect((await created).status()).toBe(201);

    await expect(page).toHaveURL(
      /\/fleets\/mercguild\/task-forces\/levski-vanguard/,
    );
    await expect(page.getByText("Levski Vanguard").first()).toBeVisible();
  });

  test("an officer stations a new Task Force at a picked place", async ({
    page,
  }) => {
    await login(page, "fieldofficer");

    await page.goto("/fleets/mercguild/task-forces/");

    await page.getByTestId("create-task-force").click();
    await page.getByTestId("input-name").fill("Levski Vanguard");
    await page
      .getByTestId("location-input")
      .locator("input")
      .pressSequentially("Levs");
    await page.getByRole("option", { name: /Levski/ }).click();

    const created = page.waitForResponse(
      (response) =>
        response.url().includes("/task-forces") &&
        response.request().method() === "POST",
    );
    await page.getByTestId("task-force-save").click();

    const response = await created;
    expect(response.status()).toBe(201);
    expect((await response.json()).homeSystem?.name).toBe("Nyx");
  });
});
