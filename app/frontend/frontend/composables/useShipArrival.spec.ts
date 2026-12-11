import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { queryClient } from "@/frontend/plugins/QueryClient";
import {
  FeatureFlagName,
  getFeaturesQueryKey,
  type Model,
} from "@/services/fyApi";
import {
  departFrom,
  endArrival,
  installShipArrival,
  SHIP_PICTURE,
  useShipArrival,
} from "./useShipArrival";

const model = { slug: "carrack", name: "Carrack" } as Model;
const page = { render: () => null };

const build = () => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      { path: "/", name: "ships", component: page },
      { path: "/ships/:slug", name: "ship", component: page },
    ],
  });
  installShipArrival(router);

  return router;
};

const buildCard = () => {
  const card = document.createElement("div");
  card.innerHTML = `<div data-arrival="${SHIP_PICTURE}"></div>`;
  document.body.append(card);

  return card;
};

const click = (card: HTMLElement, options: MouseEventInit = {}) =>
  departFrom(
    card,
    { model, picture: "/carrack.webp" },
    new MouseEvent("click", options),
  );

const open = (slug = "carrack") => ({ name: "ship", params: { slug } });

const { arrival, travelling } = useShipArrival();

let reduced = false;
let finish: () => void = () => {};
let updated: Promise<unknown> = Promise.resolve();

const scrollTo = vi.fn();

const startViewTransition = vi.fn((update: () => Promise<void>) => {
  updated = Promise.resolve().then(update);

  return {
    ready: Promise.resolve(),
    finished: new Promise<void>((resolve) => {
      finish = resolve;
    }),
  };
});

describe("useShipArrival", () => {
  beforeEach(() => {
    reduced = false;
    vi.stubGlobal("matchMedia", () => ({ matches: reduced }));
    vi.stubGlobal("scrollTo", scrollTo);
    Object.assign(document, { startViewTransition });
    queryClient.setQueryData(getFeaturesQueryKey(), [
      FeatureFlagName.SHIP_DETAIL_REDESIGN,
    ]);
  });

  afterEach(async () => {
    finish();
    await updated;
    endArrival("carrack");
    Object.assign(document, { startViewTransition: undefined });
    document.body.innerHTML = "";
    queryClient.clear();
    vi.unstubAllGlobals();
    vi.clearAllMocks();
  });

  it("carries the card's ship over to its page", async () => {
    const router = build();
    const card = buildCard();
    const stage = document.createElement("div");
    stage.className = "ship-detail";
    stage.innerHTML = `<div data-arrival="${SHIP_PICTURE}"></div>`;

    click(card);
    await router.push(open());
    document.body.append(stage);
    await updated;

    const named = (root: HTMLElement) =>
      (root.firstElementChild as HTMLElement).style.viewTransitionName;

    expect(arrival.value).toEqual({ model, picture: "/carrack.webp" });
    expect(travelling.value).toBe(true);
    expect(scrollTo).toHaveBeenCalledWith({
      top: 0,
      left: 0,
      behavior: "instant",
    });
    expect(named(card)).toBe("");
    expect(named(stage)).toBe(SHIP_PICTURE);

    finish();
    await vi.waitFor(() => expect(travelling.value).toBe(false));
    expect(named(stage)).toBe("");
  });

  const refuse = (router: ReturnType<typeof build>) =>
    router.beforeResolve((to) => to.params.slug !== "carrack");

  it("leaves the list where it is when the ship does not open", async () => {
    const router = build();
    refuse(router);
    const card = buildCard();

    click(card);
    await router.push(open());
    await updated;

    expect(startViewTransition).toHaveBeenCalled();
    expect(scrollTo).not.toHaveBeenCalled();
    expect(arrival.value).toBeUndefined();
    expect(
      (card.firstElementChild as HTMLElement).style.viewTransitionName,
    ).toBe("");
  });

  it("keeps the ship opened last when another was opened just before", async () => {
    const router = build();
    const idris = { slug: "idris-p", name: "Idris-P" } as Model;

    click(buildCard());
    const first = router.push(open());
    await vi.waitFor(() => expect(startViewTransition).toHaveBeenCalledOnce());
    const finishFirst = finish;

    departFrom(
      buildCard(),
      { model: idris, picture: "/idris.webp" },
      new MouseEvent("click"),
    );
    await Promise.all([first, router.push(open("idris-p"))]);
    finishFirst();
    await updated;

    expect(router.currentRoute.value.params.slug).toBe("idris-p");
    expect(arrival.value?.model).toEqual(idris);
    expect(travelling.value).toBe(true);

    endArrival("idris-p");
  });

  it("shows the ship without moving it where motion is unwanted", async () => {
    reduced = true;

    click(buildCard());
    await build().push(open());

    expect(arrival.value?.model).toEqual(model);
    expect(startViewTransition).not.toHaveBeenCalled();
  });

  it("shows the ship in a browser without view transitions", async () => {
    Object.assign(document, { startViewTransition: undefined });

    click(buildCard());
    await build().push(open());

    expect(arrival.value?.model).toEqual(model);
    expect(travelling.value).toBe(false);
  });

  it("leaves a link opened in a new tab alone", async () => {
    click(buildCard(), { metaKey: true });
    await build().push(open());

    expect(arrival.value).toBeUndefined();
  });

  it("leaves another ship's page alone", async () => {
    click(buildCard());
    await build().push(open("idris-p"));

    expect(arrival.value).toBeUndefined();
  });

  it("leaves the old ship page alone", async () => {
    queryClient.setQueryData(getFeaturesQueryKey(), []);

    click(buildCard());
    await build().push(open());

    expect(arrival.value).toBeUndefined();
  });
});
