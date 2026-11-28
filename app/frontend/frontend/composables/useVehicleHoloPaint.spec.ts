type Paint = { id: string; name: string };
import { useVehicleHoloPaint } from "./useVehicleHoloPaint";

const paint = (id: string): Paint => ({ id, name: id });

describe("useVehicleHoloPaint", () => {
  it("offers only the vehicle's own paints and puts the first on", () => {
    const holoPaints = ref([paint("a"), paint("b"), paint("c")]);
    const holoPaintId = ref<string>();

    const { ownHoloPaints } = useVehicleHoloPaint(
      ["c", "b"],
      holoPaints,
      holoPaintId,
    );

    expect(ownHoloPaints.value.map(({ id }) => id)).toEqual(["b", "c"]);
    expect(holoPaintId.value).toBe("b");
  });

  it("puts a paint on once the paints arrive", async () => {
    const holoPaints = ref<Paint[]>([]);
    const holoPaintId = ref<string>();

    useVehicleHoloPaint(["b"], holoPaints, holoPaintId);
    holoPaints.value = [paint("a"), paint("b")];
    await nextTick();

    expect(holoPaintId.value).toBe("b");
  });

  it("keeps the ship's own colours once the reader picks them", async () => {
    const holoPaints = ref([paint("b")]);
    const holoPaintId = ref<string>();

    const { pickHoloPaint } = useVehicleHoloPaint(
      ["b"],
      holoPaints,
      holoPaintId,
    );
    pickHoloPaint(undefined);
    holoPaints.value = [paint("b")];
    await nextTick();

    expect(holoPaintId.value).toBeUndefined();
  });

  it("leaves a vehicle without paints in the ship's own colours", () => {
    const holoPaintId = ref<string>();

    useVehicleHoloPaint([], ref([paint("a")]), holoPaintId);

    expect(holoPaintId.value).toBeUndefined();
  });
});
