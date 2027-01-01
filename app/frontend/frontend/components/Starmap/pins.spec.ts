import { stackPins } from "./pins";

const pin = (key: string, x = 0, y = 0) => ({ key, x, y });
const levels = (pins: ReturnType<typeof pin>[]) =>
  stackPins(pins).map(({ key, level, more }) => [key, level, more]);

describe("stackPins", () => {
  it("leaves pins alone that are apart", () => {
    expect(levels([pin("a"), pin("b", 100), pin("c", 0, 100)])).toEqual([
      ["a", 1, 0],
      ["b", 1, 0],
      ["c", 1, 0],
    ]);
  });

  it("stands those that would cover each other over one another", () => {
    expect(levels([pin("a"), pin("far", 100), pin("b", 10, 5)])).toEqual([
      ["a", 1, 0],
      ["far", 1, 0],
      ["b", 2, 0],
    ]);
  });

  it("stands a stack over the place of its lowest", () => {
    const shifts = stackPins([pin("a", 50, 50), pin("b", 60, 35)]).map(
      ({ shift }) => shift,
    );

    expect(shifts).toEqual([
      { x: 0, y: 0 },
      { x: -10, y: 15 },
    ]);
  });

  it("counts the rest of a crowd on the topmost", () => {
    expect(levels(["a", "b", "c", "d", "e"].map((key) => pin(key)))).toEqual([
      ["a", 1, 0],
      ["b", 2, 0],
      ["c", 3, 2],
      ["d", 0, 0],
      ["e", 0, 0],
    ]);
  });
});
