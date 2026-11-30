import { describe, it, expect } from "vitest";
import type {
  MediaFile,
  Model,
  ModelMedia,
  ModelMetrics,
} from "@/services/fyApi";
import {
  ModelStateEnum,
  ModelViewEnum,
  modelHasState,
  modelStateHolo,
  modelStateMetrics,
  modelStateTexturedHolo,
  modelStateView,
  useModelStates,
} from "./useModelStates";

function file(name: string): MediaFile {
  return {
    name,
    url: `https://cdn.test/${name}`,
    largeUrl: `https://cdn.test/${name}?large`,
  } as MediaFile;
}

function model(
  media: Partial<ModelMedia> = {},
  metrics: Partial<ModelMetrics> = {},
): Model {
  return {
    media: { ...media },
    metrics: {
      length: 30,
      beam: 20,
      height: 10,
      fleetchartOffsetLength: 32,
      ...metrics,
    },
  } as Model;
}

describe("the states a model offers", () => {
  it("offers flight alone when nothing else is uploaded", () => {
    const { availableStates } = useModelStates(model());

    expect(availableStates.value).toEqual([ModelStateEnum.FLIGHT]);
  });

  it("offers a state that has only a measurement", () => {
    const { availableStates } = useModelStates(model({}, { landedHeight: 12 }));

    expect(availableStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.LANDED,
    ]);
  });

  it("offers a state that has only images", () => {
    const { availableStates } = useModelStates(
      model({ extendedPortView: file("ext-side") }),
    );

    expect(availableStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.EXTENDED,
    ]);
  });

  it("keeps them in flight, extended, landed order", () => {
    const { availableStates } = useModelStates(
      model({ landedHolo: file("landed"), extendedHolo: file("extended") }),
    );

    expect(availableStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.EXTENDED,
      ModelStateEnum.LANDED,
    ]);
  });

  it("follows a ref, so a page that swaps its model re-reads them", () => {
    const current = ref(model());
    const { availableStates } = useModelStates(current);

    expect(availableStates.value).toEqual([ModelStateEnum.FLIGHT]);

    current.value = model({ landedHolo: file("landed") });

    expect(availableStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.LANDED,
    ]);
  });

  it("counts landed images but not a landed state on a bare model", () => {
    expect(modelHasState(model(), ModelStateEnum.FLIGHT)).toBe(true);
    expect(modelHasState(model(), ModelStateEnum.LANDED)).toBe(false);
    expect(
      modelHasState(
        model({ landedTopViewColored: file("lt") }),
        ModelStateEnum.LANDED,
      ),
    ).toBe(true);
  });
});

describe("the states the image toolbar offers", () => {
  it("lists only the states with a holo of their own", () => {
    const { holoStates } = useModelStates(
      model({
        holo: file("holo"),
        landedHolo: file("landed"),
        extendedTopView: file("ext-top"),
      }),
    );

    expect(holoStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.LANDED,
    ]);
  });

  it("is empty for a model with no holo at all", () => {
    const { holoStates } = useModelStates(model({ landedTopView: file("lt") }));

    expect(holoStates.value).toEqual([]);
  });
});

describe("resolving a persisted state", () => {
  it("keeps a state the model has", () => {
    const { resolveState } = useModelStates(
      model({ landedHolo: file("landed") }),
    );

    expect(resolveState(ModelStateEnum.LANDED)).toBe(ModelStateEnum.LANDED);
  });

  it("falls back to flight on a model that does not have it", () => {
    const { resolveState } = useModelStates(model());

    expect(resolveState(ModelStateEnum.LANDED)).toBe(ModelStateEnum.FLIGHT);
  });
});

describe("what the extra exports offer", () => {
  it("offers a state whose only holo is the lite export", () => {
    const { holoStates } = useModelStates(
      model({ holo: file("holo"), landedHoloLite: file("landed-lite") }),
    );

    expect(holoStates.value).toEqual([
      ModelStateEnum.FLIGHT,
      ModelStateEnum.LANDED,
    ]);
  });

  it("offers a state whose only images are from behind", () => {
    expect(
      modelHasState(
        model({ extendedRearView: file("ext-rear") }),
        ModelStateEnum.EXTENDED,
      ),
    ).toBe(true);
  });

  it("falls back to the flight view from behind like any other", () => {
    const subject = model({ starboardView: file("starboard") });

    expect(
      modelStateView(subject, ModelStateEnum.LANDED, ModelViewEnum.STARBOARD)
        .regular?.name,
    ).toBe("starboard");
  });
});

describe("picking the holo", () => {
  it("takes the state's own holo", () => {
    const subject = model({ holo: file("holo"), landedHolo: file("landed") });

    expect(modelStateHolo(subject, ModelStateEnum.LANDED)?.name).toBe("landed");
  });

  it("falls back to the flying holo, so a state with images alone still renders one", () => {
    const subject = model({ holo: file("holo"), landedTopView: file("lt") });

    expect(modelStateHolo(subject, ModelStateEnum.LANDED)?.name).toBe("holo");
  });

  // Uploaded landed-first, with no flying mesh behind it: the 3D view has to open
  // the holo the model does have rather than nothing at all.
  it("takes the only holo there is when the flying one is missing", () => {
    const subject = model({ landedHolo: file("landed") });

    expect(modelStateHolo(subject, ModelStateEnum.FLIGHT)?.name).toBe("landed");
  });

  it("leaves the lite export alone unless asked for it", () => {
    const subject = model({ holo: file("holo"), holoLite: file("lite") });

    expect(modelStateHolo(subject, ModelStateEnum.FLIGHT)?.name).toBe("holo");
    expect(
      modelStateHolo(subject, ModelStateEnum.FLIGHT, { lite: true })?.name,
    ).toBe("lite");
  });

  it("takes the full holo where the state has no lite export", () => {
    const subject = model({ holo: file("holo") });

    expect(
      modelStateHolo(subject, ModelStateEnum.FLIGHT, { lite: true })?.name,
    ).toBe("holo");
  });

  it("shows a state's lite export where it has no full one, even off a phone", () => {
    const subject = model({
      holo: file("holo"),
      landedHoloLite: file("landed-lite"),
    });

    expect(modelStateHolo(subject, ModelStateEnum.LANDED)?.name).toBe(
      "landed-lite",
    );
  });

  it("finds a model's only holo when that one is a lite export", () => {
    const subject = model({ landedHoloLite: file("landed-lite") });

    expect(modelStateHolo(subject, ModelStateEnum.FLIGHT)?.name).toBe(
      "landed-lite",
    );
  });

  // The pose asked for matters more than the file size.
  it("prefers the state's full holo over the flying lite one", () => {
    const subject = model({
      holoLite: file("lite"),
      landedHolo: file("landed"),
    });

    expect(
      modelStateHolo(subject, ModelStateEnum.LANDED, { lite: true })?.name,
    ).toBe("landed");
  });
});

describe("picking the textured holo", () => {
  it("takes the state's own painted export", () => {
    const subject = model({
      holoTextured: file("textured"),
      extendedHoloTexturedLite: file("extended-textured-lite"),
      landedHoloTextured: file("landed-textured"),
    });

    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.LANDED),
    ).toMatchObject({ file: { name: "landed-textured" }, lite: false });
    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.EXTENDED),
    ).toMatchObject({ file: { name: "extended-textured-lite" }, lite: true });
  });

  // The switch sits beside the state it shows, so another pose's export would
  // change the pose under the reader.
  it("leaves a state without a painted export of its own without one", () => {
    const subject = model({ holoTextured: file("textured") });

    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.LANDED),
    ).toBeUndefined();
    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.EXTENDED),
    ).toBeUndefined();
  });

  it("says when it took the lite export, whose paint maps differ", () => {
    const subject = model({
      holoTextured: file("textured"),
      holoTexturedLite: file("textured-lite"),
    });

    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.FLIGHT),
    ).toMatchObject({ file: { name: "textured" }, lite: false });
    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.FLIGHT, { lite: true }),
    ).toMatchObject({ file: { name: "textured-lite" }, lite: true });
  });

  it("takes the other export where the state has only one", () => {
    const subject = model({
      holoTexturedLite: file("textured-lite"),
      landedHoloTextured: file("landed-textured"),
    });

    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.FLIGHT),
    ).toMatchObject({ file: { name: "textured-lite" }, lite: true });
    expect(
      modelStateTexturedHolo(subject, ModelStateEnum.LANDED, { lite: true }),
    ).toMatchObject({ file: { name: "landed-textured" }, lite: false });
  });
});

describe("picking a view", () => {
  it("takes the state's pair, coloured and not", () => {
    const subject = model({
      portView: file("side"),
      landedPortView: file("landed-side"),
      landedPortViewColored: file("landed-side-colored"),
    });

    expect(
      modelStateView(subject, ModelStateEnum.LANDED, ModelViewEnum.PORT),
    ).toEqual({
      regular: expect.objectContaining({ name: "landed-side" }),
      colored: expect.objectContaining({ name: "landed-side-colored" }),
    });
  });

  // The extended set the site has today is partial on several hulls: the toggle
  // must not blank a view the state happens not to carry.
  it("falls back to the flight pair for a view the state is missing", () => {
    const subject = model({
      frontView: file("front"),
      frontViewColored: file("front-colored"),
      landedPortView: file("landed-side"),
    });

    expect(
      modelStateView(subject, ModelStateEnum.LANDED, ModelViewEnum.FRONT),
    ).toEqual({
      regular: expect.objectContaining({ name: "front" }),
      colored: expect.objectContaining({ name: "front-colored" }),
    });
  });

  it("does not fall back when the state has the coloured one only", () => {
    const subject = model({
      topView: file("top"),
      landedTopViewColored: file("landed-top-colored"),
    });

    expect(
      modelStateView(subject, ModelStateEnum.LANDED, ModelViewEnum.TOP),
    ).toEqual({
      regular: undefined,
      colored: expect.objectContaining({ name: "landed-top-colored" }),
    });
  });
});

describe("picking the metrics", () => {
  it("reads the flight figures as they are", () => {
    expect(modelStateMetrics(model(), ModelStateEnum.FLIGHT)).toEqual({
      length: 30,
      beam: 20,
      height: 10,
      fleetchartLength: 32,
      fleetchartBeam: 20,
    });
  });

  // The Sabre Raven EX: the gear changes the height and nothing else.
  it("swaps only the figures the state measured", () => {
    const subject = model({}, { landedHeight: 12.5 });

    expect(modelStateMetrics(subject, ModelStateEnum.LANDED)).toMatchObject({
      length: 30,
      beam: 20,
      height: 12.5,
    });
  });

  it("draws at the state's own fleetchart offset where it has one", () => {
    const subject = model(
      {},
      { landedLength: 34, landedFleetchartOffsetLength: 36 },
    );

    expect(
      modelStateMetrics(subject, ModelStateEnum.LANDED).fleetchartLength,
    ).toBe(36);
  });

  it("falls back to the state's measurement, then to the flight offset", () => {
    expect(
      modelStateMetrics(model({}, { landedLength: 34 }), ModelStateEnum.LANDED)
        .fleetchartLength,
    ).toBe(34);
    expect(
      modelStateMetrics(model(), ModelStateEnum.LANDED).fleetchartLength,
    ).toBe(32);
  });
});
