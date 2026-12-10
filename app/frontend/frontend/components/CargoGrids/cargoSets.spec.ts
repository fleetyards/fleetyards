import { describe, expect, it } from "vitest";
import {
  CargoSetModesEnum,
  cargoSizes,
  encodeCargoSets,
  MAX_QUANTITY,
  packSet,
  parseCargoSets,
  type CargoSet,
} from "./cargoSets";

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

const count = (
  quantity: number,
  size: number,
  commodity?: string,
): CargoSet => ({ commodity, mode: CargoSetModesEnum.COUNT, quantity, size });

describe("packSet", () => {
  it("fills the largest containers first and smaller ones with the rest", () => {
    expect(packSet(amount(100, 8))).toMatchObject({
      parts: [
        { size: 8, quantity: 12 },
        { size: 4, quantity: 1 },
      ],
      scu: 100,
      count: 13,
      leftOver: 0,
    });
  });

  it("leaves over what the commodity has no container for", () => {
    expect(packSet(amount(50, 8), [8, 4])).toMatchObject({
      parts: [{ size: 8, quantity: 6 }],
      scu: 48,
      leftOver: 2,
    });
  });

  it("takes the smallest container when all are larger than asked for", () => {
    expect(packSet(amount(9, 1), [8, 4])).toMatchObject({
      size: 4,
      parts: [{ size: 4, quantity: 2 }],
      leftOver: 1,
    });
  });

  it("counts containers out as given", () => {
    expect(packSet(count(3, 16))).toMatchObject({
      parts: [{ size: 16, quantity: 3 }],
      scu: 48,
      leftOver: 0,
    });
  });

  it.each([0, -4, Number.NaN])("loads nothing for %s", (quantity) => {
    expect(packSet(amount(quantity, 8)).parts).toEqual([]);
    expect(packSet(count(quantity, 8)).parts).toEqual([]);
  });
});

describe("cargoSizes", () => {
  it("keeps the whole sizes a commodity comes in", () => {
    expect(cargoSizes([0.125, 4, 8])).toEqual([8, 4]);
  });

  it("offers every size where none is known", () => {
    expect(cargoSizes([])).toHaveLength(7);
    expect(cargoSizes([0.125])).toHaveLength(7);
    expect(cargoSizes(undefined)).toHaveLength(7);
  });
});

describe("the address", () => {
  it("brings sets back as they were", () => {
    const sets = [amount(100, 8, "agricium-ore"), count(3, 16), amount(5, 2)];

    expect(encodeCargoSets(sets)).toEqual({
      cargo: "agricium-ore:100@8,3x16,5@2",
    });
    expect(parseCargoSets(encodeCargoSets(sets))).toEqual(sets);
  });

  it("stays a plain count where the load is one", () => {
    expect(encodeCargoSets([count(10, 8), count(4, 4)])).toEqual({
      containers: "8x10,4x4",
    });
    expect(parseCargoSets({ containers: "8x10,4x4" })).toEqual([
      count(10, 8),
      count(4, 4),
    ]);
  });

  it("keeps two sets of one size apart", () => {
    const sets = [count(1, 8), count(2, 8)];

    expect(parseCargoSets(encodeCargoSets(sets))).toEqual(sets);
  });

  it("is empty without a load", () => {
    expect(encodeCargoSets([])).toEqual({});
  });

  it("drops what it cannot read", () => {
    expect(
      parseCargoSets({ cargo: "gold:5@3,gold:x8,0x8,<b>:1@8,gold:2@8" }),
    ).toEqual([amount(2, 8, "gold")]);
    expect(parseCargoSets({ cargo: ["1x8"] })).toEqual([]);
  });

  it("caps a quantity", () => {
    expect(parseCargoSets({ cargo: "99999999x1" })).toEqual([
      count(MAX_QUANTITY, 1),
    ]);
  });
});
