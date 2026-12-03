import { afterEach, describe, expect, it } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import TransferTable from "./index.vue";
import type { InventoryTransfer } from "@/services/fyApi";

let wrapper: ReturnType<typeof mount> | undefined;

afterEach(() => {
  wrapper?.unmount();
  wrapper = undefined;
});

const transfer = (lines: Record<string, unknown>[]) =>
  ({
    id: "transfer-1",
    state: "completed",
    immediate: true,
    lines,
  }) as unknown as InventoryTransfer;

const build = async (lines: Record<string, unknown>[]) => {
  wrapper = mount(TransferTable, {
    props: { transfers: [transfer(lines)], direction: "outgoing" },
    global: {
      plugins: [createTestingPinia()],
      stubs: { CatalogueItemPopover: true, RouterLink: true },
      directives: { Tooltip: {} },
    },
  });

  await flushPromises();

  return wrapper;
};

describe("TransferTable", () => {
  it("shows the grade of each commodity line", async () => {
    await build([
      {
        id: "line-1",
        name: "Gold",
        category: "commodity",
        unit: "scu",
        quantity: 0.606,
        quality: 786,
      },
    ]);

    expect(
      wrapper!.find('[data-test="transfer-line-lot-line-1"]').text(),
    ).toContain("786");
  });

  it("leaves a line without a grade unlabelled", async () => {
    await build([
      {
        id: "line-1",
        name: "Medpen",
        category: "consumable",
        unit: "units",
        quantity: 5,
        quality: 0,
      },
    ]);

    expect(
      wrapper!.find('[data-test="transfer-line-lot-line-1"]').exists(),
    ).toBe(false);
  });
});
