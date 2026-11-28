import { useVehicleHoloPaint } from "./useVehicleHoloPaint";

type Paint = { id: string; name: string };

const paint = (id: string): Paint => ({ id, name: id });

describe("useVehicleHoloPaint", () => {
  it("paints the holo in the vehicle's own paint", () => {
    const holoPaintId = ref<string>();

    useVehicleHoloPaint(
      ["c", "b"],
      ref([paint("a"), paint("b"), paint("c")]),
      holoPaintId,
    );

    expect(holoPaintId.value).toBe("b");
  });

  it("puts the paint on once the paints arrive", async () => {
    const holoPaints = ref<Paint[]>([]);
    const holoPaintId = ref<string>();

    useVehicleHoloPaint(["b"], holoPaints, holoPaintId);
    holoPaints.value = [paint("a"), paint("b")];
    await nextTick();

    expect(holoPaintId.value).toBe("b");
  });

  it("leaves a vehicle without a paint the holo has in the ship's own colours", () => {
    const holoPaintId = ref<string>();

    useVehicleHoloPaint(["x"], ref([paint("a")]), holoPaintId);

    expect(holoPaintId.value).toBeUndefined();
  });
});
