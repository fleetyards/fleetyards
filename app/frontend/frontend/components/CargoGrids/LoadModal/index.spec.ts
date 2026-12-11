import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import {
  CargoItemKindsEnum,
  CargoSetModesEnum,
  type CargoSet,
} from "../cargoSets";
import Component from "./index.vue";

const onLoad = vi.fn<(sets: CargoSet[]) => void>();

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  component: vi.fn().mockResolvedValue({
    name: "MISC Ore Pod",
    gridCells: { x: 2, y: 2, z: 2 },
    media: {},
  }),
  commodities: vi.fn().mockResolvedValue({ items: [] }),
  useCommodities: () => ({
    data: ref({
      items: [{ slug: "iron", name: "Iron", containerSizes: [0.125, 4, 8] }],
    }),
    isLoading: ref(false),
  }),
}));

const mountModal = async (
  sets: CargoSet[],
  props: { maxSize?: number; capacity?: { ship: string; scu: number } } = {},
) => {
  const wrapper = await mountWithDefaults(Component, {
    props: { sets, onLoad, ...props },
  });
  await flushPromises();

  return wrapper;
};

const amount = (
  quantity: number,
  size: number,
  commodity?: string,
): CargoSet => ({
  commodity,
  mode: CargoSetModesEnum.AMOUNT,
  quantity,
  size,
});

describe("CargoGridsLoadModal", () => {
  beforeEach(() => {
    onLoad.mockClear();
  });

  it("shows the containers an amount is split into", async () => {
    const wrapper = await mountModal([amount(100, 8)]);
    const result = wrapper.find('[data-test="cargo-set-result"]').text();

    expect(result).toMatch(/12 × 8 SCU/);
    expect(result).toMatch(/1 × 4 SCU/);
  });

  it("offers only the sizes the commodity and the ship take", async () => {
    const wrapper = await mountModal([amount(50, 8, "iron")], { maxSize: 4 });
    const disabled = [1, 2, 4, 8, 16, 24, 32].filter(
      (size) =>
        wrapper
          .find(`[data-test="cargo-set-size-${size}"]`)
          .attributes("disabled") !== undefined,
    );

    expect(disabled).toEqual([1, 2, 8, 16, 24, 32]);
  });

  it("says what is left over", async () => {
    const wrapper = await mountModal([amount(50, 8, "iron")]);

    expect(wrapper.find(".set__warning").text()).toContain("2 SCU");
  });

  it("hands back only the sets that load something", async () => {
    const wrapper = await mountModal([amount(100, 8)]);

    await wrapper.find('[data-test="cargo-set-add"]').trigger("click");
    expect(wrapper.findAll('[data-test="cargo-set"]')).toHaveLength(2);

    await wrapper.find("form").trigger("submit");
    expect(onLoad).toHaveBeenCalledWith([amount(100, 8)]);
  });

  it("empties the hold once every set is removed", async () => {
    const wrapper = await mountModal([amount(100, 8)]);

    await wrapper.find('[data-test="cargo-set-remove"]').trigger("click");
    await wrapper.find("form").trigger("submit");

    expect(onLoad).toHaveBeenCalledWith([]);
  });

  it("counts containers instead of SCU", async () => {
    const wrapper = await mountModal([amount(3, 16)]);

    await wrapper.find('[data-test="cargo-set-count"]').trigger("click");
    await wrapper.find("form").trigger("submit");

    expect(onLoad).toHaveBeenCalledWith([
      { ...amount(3, 16), mode: CargoSetModesEnum.COUNT },
    ]);
  });

  it("keeps what is loaded as it is", async () => {
    const pods = {
      item: { kind: CargoItemKindsEnum.COMPONENT, slug: "misc-ore-pod" },
      mode: CargoSetModesEnum.COUNT,
      quantity: 2,
      size: 0,
    };
    const wrapper = await mountModal([pods]);

    expect(wrapper.find('[data-test="cargo-set-item"]').text()).toBe(
      "MISC Ore Pod",
    );
    expect(wrapper.find('[data-test="cargo-set-amount"]').exists()).toBe(false);

    await wrapper.find("form").trigger("submit");
    expect(onLoad).toHaveBeenCalledWith([
      expect.objectContaining({ ...pods, size: 8 }),
    ]);
  });
});
