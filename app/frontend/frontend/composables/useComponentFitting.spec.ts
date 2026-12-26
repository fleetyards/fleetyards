import { describe, expect, it, vi } from "vitest";
import {
  type BlueprintCostSlot,
  BlueprintRampEnum,
  ComponentTypeEnum,
  type Hardpoint,
  HardpointCategoryEnum,
  type LoadoutSlot,
  type ModelModule,
  VehicleLoadoutItemTypeEnum,
} from "@/services/fyApi";
import {
  COMPONENT_TABS,
  componentTabOf,
  filedCategory,
  loadoutValues,
  lowerIsBetter,
  useComponentFitting,
} from "./useComponentFitting";
import type { CraftedPart } from "./craftedComponent";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => key,
    toNumber: (value: number) => String(value),
  }),
}));

describe("lowerIsBetter", () => {
  it("reads signatures, times, cooldowns, draws and fuel burn as better smaller", () => {
    [
      "signatureEm",
      "signatureIr",
      "powerConsumption",
      "quantumDrives.spoolUpTime",
      "quantumDrives.fuelConsumption",
      "controllers.reconfigurationCooldown",
      "thrusters.fuelBurn",
      "missiles.lockTime",
      "weapons.heatPerShot",
    ].forEach((key) => expect(lowerIsBetter(key), key).toBe(true));
  });

  it("reads output, damage and speed as better larger", () => {
    [
      "shields.hp",
      "powerPlants.output",
      "weapons.burstDps",
      "quantumDrives.speed",
      "missiles.lockRange",
    ].forEach((key) => expect(lowerIsBetter(key), key).toBe(false));
  });
});

describe("graft", () => {
  const port = (
    name: string,
    attributes: Partial<LoadoutSlot> = {},
  ): LoadoutSlot =>
    ({
      name,
      hardpointId: `port-${name}`,
      category: "unknown",
      types: [],
      editable: true,
      slots: [],
      ...attributes,
    }) as LoadoutSlot;

  it("leaves out a part's empty ports nothing is fitted to, as the editor does", () => {
    const fitting = useComponentFitting();
    const hull = port("hardpoint_gun_nose", {
      category: "weapon_mounts",
      types: ["Turret"],
      stock: { id: "gimbal", name: "Gimbal" },
      slots: [
        port("hardpoint_class_2", {
          category: "weapons",
          types: ["WeaponGun"],
          stock: { id: "gun", name: "Gun" },
          slots: [port("bar1", { types: ["WeaponAttachment"] })],
        }),
      ],
    } as Partial<LoadoutSlot>);
    fitting.learn([hull]);

    const [nose] = fitting.graft(
      [{ id: "hp-nose", name: "hardpoint_gun_nose" } as Hardpoint],
      fitting.resolve([hull], {}),
    );

    expect(nose.hardpoints?.map((hp) => hp.name)).toEqual([
      "hardpoint_class_2",
    ]);
    expect(nose.hardpoints?.[0].hardpoints).toEqual([]);
  });

  it("files a gun port by what sits in it, a gimbal or a bare gun", () => {
    const fitting = useComponentFitting();
    const gimbal = {
      id: "gimbal",
      name: "Gimbal",
      type: "Turret",
      category: "weapon_mounts",
    };
    const gun = {
      id: "gun",
      name: "Gun",
      type: "WeaponGun",
      category: "weapons",
    };
    const hull = [
      port("turret_gun", {
        category: "weapons",
        stock: gimbal,
      } as Partial<LoadoutSlot>),
      port("wing_gun", {
        category: "weapon_mounts",
        stock: gun,
      } as Partial<LoadoutSlot>),
    ];
    fitting.learn(hull);

    const grafted = fitting.graft(
      hull.map(({ name }) => ({ id: name, name }) as Hardpoint),
      fitting.resolve(hull, {}),
    );

    expect(grafted.map((hp) => hp.category)).toEqual([
      "weapon_mounts",
      "weapons",
    ]);
  });

  it("fills a module slot with the module the loadout fits", () => {
    const fitting = useComponentFitting();
    const hull = port("hardpoint_rear_module", { category: "module" });
    fitting.learn([hull]);
    fitting.learnModules([
      {
        id: "cargo-module",
        name: "Cargo Module",
        slot: "hardpoint_rear_module",
      } as ModelModule,
    ]);

    const [slot] = fitting.graft(
      [{ id: "hp-rear", name: "hardpoint_rear_module" } as Hardpoint],
      fitting.resolve([hull], { hardpoint_rear_module: "cargo-module" }),
    );

    expect(slot.component?.name).toBe("Cargo Module");
  });
});

describe("crafting", () => {
  const recipe: BlueprintCostSlot[] = [
    {
      position: 0,
      options: [],
      modifiers: [
        {
          propertyKey: "gpp_shield_maxhealth",
          ramp: BlueprintRampEnum.LINEAR,
          startQuality: 0,
          endQuality: 1000,
          modifierAtStart: 0.8,
          modifierAtEnd: 1.2,
        },
      ],
    },
  ];

  const shieldSlot = (name: string) =>
    ({
      name,
      hardpointId: `port-${name}`,
      category: "shieldgenerator",
      types: ["Shield"],
      editable: true,
      stock: { id: "shield", name: "Shield", typeData: { maxHealth: 1000 } },
      slots: [],
    }) as LoadoutSlot;

  const crafted = (quality: number): CraftedPart => ({
    blueprintId: "bp",
    blueprintSlug: "bp-shield",
    qualities: { 0: quality },
  });

  const shieldsTab = COMPONENT_TABS.find((tab) => tab.id === "shields")!;

  it("reads a crafted part's figures off its recipe once the recipe is in", () => {
    const fitting = useComponentFitting();
    const slots = [shieldSlot("hardpoint_shield")];
    fitting.learn(slots);

    const before = fitting.resolve(slots, {}, { hardpoint_shield: crafted(0) });
    expect(before[0].content?.typeData).toEqual({ maxHealth: 1000 });

    fitting.learnRecipe("bp", recipe);
    const [entry] = fitting.resolve(
      slots,
      {},
      { hardpoint_shield: crafted(0) },
    );

    expect(entry.crafted).toEqual(crafted(0));
    expect(entry.content?.typeData).toEqual({ maxHealth: 800 });
  });

  it("marks a socket crafted, and changed when only its crafting moved", () => {
    const fitting = useComponentFitting();
    const slots = [shieldSlot("hardpoint_shield")];
    fitting.learn(slots);
    fitting.learnRecipe("bp", recipe);

    const saved = fitting.resolve(slots, {}, { hardpoint_shield: crafted(0) });
    const now = fitting.resolve(slots, {}, { hardpoint_shield: crafted(900) });

    const [socket] = fitting.groups(now, shieldsTab, { saved })[0].slots;
    expect(socket.item?.crafted).toBe(true);
    expect(socket.changed).toBe(true);

    const [unchanged] = fitting.groups(saved, shieldsTab, { saved })[0].slots;
    expect(unchanged.changed).toBe(false);
  });

  it("stacks two slots only when they are crafted alike", () => {
    const fitting = useComponentFitting();
    const slots = [shieldSlot("shield_left"), shieldSlot("shield_right")];
    fitting.learn(slots);

    const alike = fitting.resolve(
      slots,
      {},
      { shield_left: crafted(700), shield_right: crafted(700) },
    );
    const apart = fitting.resolve(slots, {}, { shield_left: crafted(700) });

    const count = (tree: ReturnType<typeof fitting.resolve>) =>
      fitting.groups(tree, shieldsTab).flatMap((group) => group.slots).length;

    expect(count(alike)).toBe(1);
    expect(count(apart)).toBe(2);
  });
});

describe("graft of crafted parts", () => {
  it("keeps two parts crafted apart from stacking on the hardpoint list", () => {
    const fitting = useComponentFitting();
    const slot = (name: string) =>
      ({
        name,
        hardpointId: `port-${name}`,
        category: "shieldgenerator",
        types: ["Shield"],
        editable: true,
        stock: { id: "shield", name: "Shield" },
        slots: [],
      }) as LoadoutSlot;
    const slots = [slot("shield_left"), slot("shield_right")];
    fitting.learn(slots);
    const crafted = (quality: number): CraftedPart => ({
      blueprintId: "bp",
      blueprintSlug: "bp-shield",
      qualities: { 0: quality },
    });

    const keys = (left: number, right: number) =>
      fitting
        .graft(
          [
            { id: "hp-left", name: "shield_left", groupKey: "shield" },
            { id: "hp-right", name: "shield_right", groupKey: "shield" },
          ] as Hardpoint[],
          fitting.resolve(
            slots,
            {},
            { shield_left: crafted(left), shield_right: crafted(right) },
          ),
        )
        .map((hardpoint) => hardpoint.groupKey);

    const [left, right] = keys(100, 900);
    expect(left).not.toEqual(right);

    const [same, alike] = keys(700, 700);
    expect(same).toEqual(alike);
  });
});

describe("crafted parts in new ports", () => {
  const port = (name: string, attributes: Partial<LoadoutSlot> = {}) =>
    ({
      name,
      hardpointId: `port-${name}`,
      category: "weapons",
      types: ["WeaponGun"],
      editable: true,
      slots: [],
      ...attributes,
    }) as LoadoutSlot;

  it("stacks parts crafted alike in ports a swapped-in mount brings", () => {
    const fitting = useComponentFitting();
    const gun = { id: "gun", name: "Gun" };
    const hull = port("hardpoint_turret", {
      category: "turret",
      types: ["Turret"],
      stock: { id: "turret", name: "Turret" },
      slots: [
        port("gun_left", { stock: gun }),
        port("gun_right", { stock: gun }),
      ],
    } as Partial<LoadoutSlot>);
    fitting.learn([hull]);
    const crafted: CraftedPart = {
      blueprintId: "bp",
      blueprintSlug: "bp-gun",
      qualities: { 0: 800 },
    };

    const [turret] = fitting.graft(
      [{ id: "hp-turret", name: "hardpoint_turret" } as Hardpoint],
      fitting.resolve(
        [hull],
        {},
        {
          "hardpoint_turret/gun_left": crafted,
          "hardpoint_turret/gun_right": crafted,
        },
      ),
    );

    const [left, right] = turret.hardpoints ?? [];
    expect(left.groupKey).toEqual(right.groupKey);
  });
});

describe("learnModules", () => {
  it("marks the parts in a module's ports a recipe makes", () => {
    const fitting = useComponentFitting();
    fitting.learnModules(
      [
        {
          id: "m1",
          name: "Combat Module",
          slot: "hardpoint_module",
          hardpoints: [
            {
              id: "hp-shield",
              name: "hardpoint_shield",
              category: "shieldgenerator",
              component: { id: "shield", name: "Shield" },
            },
            {
              id: "hp-cooler",
              name: "hardpoint_cooler",
              category: "cooler",
              component: { id: "cooler", name: "Cooler" },
            },
          ],
        } as unknown as ModelModule,
      ],
      ["shield"],
    );

    expect(fitting.components.value.shield.craftable).toBe(true);
    expect(fitting.components.value.cooler.craftable).toBe(false);
  });
  it("knows a module by its holo, so the preview draws it in its slot", () => {
    const fitting = useComponentFitting();
    fitting.learnModules([
      {
        id: "cargo",
        name: "Cargo Module",
        slot: "hardpoint_module",
        holoUrl: "https://example.test/cargo.glb",
        hardpoints: [],
      } as unknown as ModelModule,
    ]);

    expect(fitting.components.value.cargo.holoUrl).toBe(
      "https://example.test/cargo.glb",
    );
  });

  it("carries a module part's catalogue slug to its row", () => {
    const fitting = useComponentFitting();

    const [row] = fitting.moduleContents({
      id: "m1",
      name: "Combat Module",
      slot: "hardpoint_module",
      hardpoints: [
        {
          id: "hp-shield",
          name: "hardpoint_shield",
          category: "shieldgenerator",
          types: ["Shield"],
          component: { id: "shield", name: "Shield", slug: "shield-alpha" },
        },
      ],
    } as unknown as ModelModule);

    expect(row.item?.slug).toBe("shield-alpha");
  });

  it("says which of a module's ports the game locks", () => {
    const fitting = useComponentFitting();

    const [tractor, shield] = fitting.moduleContents({
      id: "m1",
      name: "Cargo Module",
      slot: "hardpoint_module",
      hardpoints: [
        {
          id: "hp-tractor",
          name: "hardpoint_tractor_left",
          category: "turret",
          editable: false,
          component: { id: "tractor", name: "Tractor Turret" },
        },
        {
          id: "hp-shield",
          name: "hardpoint_shield",
          category: "shieldgenerator",
          component: { id: "shield", name: "Shield" },
        },
      ],
    } as unknown as ModelModule);

    expect(tractor.lockedBy).toBe("ship");
    expect(shield.lockedBy).toBeUndefined();
  });
});

describe("loadoutValues", () => {
  it("reads a crafted item's recipe and qualities by slot path", () => {
    const { crafted } = loadoutValues([
      {
        slotPath: "hardpoint_shield",
        itemType: VehicleLoadoutItemTypeEnum.COMPONENT,
        itemId: "shield",
        crafted: {
          blueprintId: "bp",
          blueprintSlug: "bp-shield",
          qualities: [{ position: 1, quality: 250 }],
        },
      },
      {
        slotPath: "hardpoint_cooler",
        itemType: VehicleLoadoutItemTypeEnum.COMPONENT,
        itemId: "cooler",
      },
    ]);

    expect(crafted).toEqual({
      hardpoint_shield: {
        blueprintId: "bp",
        blueprintSlug: "bp-shield",
        qualities: { 1: 250 },
      },
    });
  });
});

describe("groups of stacked mounts", () => {
  const mount = (name: string): LoadoutSlot =>
    ({
      name,
      hardpointId: `port-${name}`,
      category: "weapon_mounts",
      types: ["Turret"],
      editable: true,
      stock: { id: "gimbal", name: "Gimbal" },
      slots: [
        {
          name: "hardpoint_class_2",
          hardpointId: `port-${name}-gun`,
          category: "weapons",
          types: ["WeaponGun"],
          editable: true,
          stock: { id: "gun", name: "Gun" },
          slots: [],
        },
      ],
    }) as LoadoutSlot;

  const weaponsTab = COMPONENT_TABS.find((tab) => tab.id === "weapons")!;

  it("tells the gun under a stack apart from the gun under its first mount", () => {
    const fitting = useComponentFitting();
    const slots = [mount("hardpoint_gun_left"), mount("hardpoint_gun_right")];
    fitting.learn(slots);

    const [stack] = fitting
      .groups(fitting.resolve(slots, {}), weaponsTab)
      .flatMap((group) => group.slots);

    const stackGun = stack.children?.[0];
    const firstGun = stack.stack?.[0].children?.[0];

    expect(stackGun?.id).not.toBe(firstGun?.id);
    expect(stackGun?.members).toEqual([
      "hardpoint_gun_left/hardpoint_class_2",
      "hardpoint_gun_right/hardpoint_class_2",
    ]);
    expect(firstGun?.members).toEqual(["hardpoint_gun_left/hardpoint_class_2"]);
  });
});

describe("tractor beams", () => {
  type Carried = { type: string; scKey?: string; accepts?: string[] };

  const turret = (...carried: Carried[]): LoadoutSlot =>
    ({
      name: "hardpoint_tractor_turret",
      hardpointId: "port-turret",
      category: "turret",
      types: ["Turret"],
      editable: false,
      stock: { id: "turret", name: "Remote Turret" },
      slots: carried.map(({ type, scKey, accepts }, index) => ({
        name: `turret_weapon_${index}`,
        hardpointId: `port-turret-${index}`,
        category: "unknown",
        types: accepts ?? [type],
        editable: true,
        stock: { id: `${type}-${index}`, name: type, type, scKey },
        slots: [],
      })),
    }) as LoadoutSlot;

  const beam = { type: "TractorBeam", scKey: "grin_tractorbeam_s2" };
  const gun = { type: "WeaponGun", scKey: "klwe_laserrepeater_s3" };

  const tab = (id: string) => COMPONENT_TABS.find((entry) => entry.id === id)!;

  it("files a turret that carries only a tractor beam as auxiliary", () => {
    expect(filedCategory(turret(beam))).toBe("tractor_beams");
    expect(filedCategory(turret({ type: "TowingBeam" }))).toBe("tractor_beams");
  });

  it("keeps a turret that also carries a gun a turret", () => {
    expect(filedCategory(turret(beam, gun))).toBe("turret");
  });

  it("goes by the part fitted, not the types the port accepts", () => {
    const mixed = { ...beam, accepts: ["TractorBeam", "WeaponGun"] };

    expect(filedCategory(turret(mixed))).toBe("tractor_beams");
  });

  it("reads a tractor beam the game files as a salvage head as one", () => {
    const salvageTyped = { type: "SalvageHead", scKey: "grin_tractorbeam_s3" };
    const head = { type: "SalvageHead", scKey: "salvage_head_s1" };

    expect(filedCategory(turret(salvageTyped))).toBe("tractor_beams");
    expect(filedCategory(turret(head))).toBe("turret");
  });

  it("follows what the loadout fits in place of the stock part", () => {
    const slot = turret(beam);
    slot.slots[0].fitted = { id: "gun", name: "Gun", type: "WeaponGun" };

    expect(filedCategory(slot)).toBe("turret");
  });

  it("lists the tractor turret on the auxiliary tab, not the weapons tab", () => {
    const fitting = useComponentFitting();
    const slots = [turret(beam)];
    fitting.learn(slots);
    const tree = fitting.resolve(slots, {});

    expect(fitting.hasSlots(tree, tab("auxiliary"))).toBe(true);
    expect(fitting.hasSlots(tree, tab("weapons"))).toBe(false);
  });
});

describe("ore pods", () => {
  const pod = (name: string): LoadoutSlot => ({
    name,
    hardpointId: `port-${name}`,
    category: HardpointCategoryEnum.ORE_PODS,
    types: ["Container"],
    editable: true,
    swappable: true,
    stock: { id: "pod", name: "MISC Ore Pod", type: "Container" },
    slots: [],
  });

  const cargoLift = (): LoadoutSlot => ({
    name: "hardpoint_cargobay_exterior",
    hardpointId: "port-lift",
    category: HardpointCategoryEnum.UNKNOWN,
    types: ["Container"],
    editable: false,
    stock: { id: "lift", name: "Cargo Lift", type: "Container" },
    slots: [],
  });

  const tab = (id: string) => COMPONENT_TABS.find((entry) => entry.id === id)!;

  it("lists a mining ship's pod slots on the auxiliary tab", () => {
    const fitting = useComponentFitting();
    const slots = [
      pod("hardpoint_mining_pod_1"),
      pod("hardpoint_mining_pod_2"),
    ];
    fitting.learn(slots);
    const tree = fitting.resolve(slots, {});

    expect(componentTabOf(HardpointCategoryEnum.ORE_PODS)?.id).toBe(
      "auxiliary",
    );
    expect(fitting.hasSlots(tree, tab("auxiliary"))).toBe(true);
  });

  it("leaves another Container port, a cargo lift, to the shipwright", () => {
    const fitting = useComponentFitting();
    const slots = [cargoLift()];
    fitting.learn(slots);
    const tree = fitting.resolve(slots, {});

    expect(COMPONENT_TABS.some((entry) => fitting.hasSlots(tree, entry))).toBe(
      false,
    );
  });
});

describe("parts held by a locked hull part", () => {
  const arm = (held: {
    type: ComponentTypeEnum;
    scKey: string;
  }): LoadoutSlot => ({
    name: "hardpoint_mining_arm",
    hardpointId: "port-arm",
    category: HardpointCategoryEnum.UTILITY,
    types: ["ToolArm"],
    editable: false,
    stock: { id: "arm", name: "Mining Arm" },
    slots: [
      {
        name: "hardpoint_mining_laser",
        hardpointId: "port-gimbal",
        category: HardpointCategoryEnum.UNKNOWN,
        types: ["UtilityTurret"],
        editable: true,
        stock: {
          id: "gimbal",
          name: "Gimbal",
          type: ComponentTypeEnum.UTILITY_TURRET,
        },
        slots: [
          {
            name: "hardpoint_mining_laser",
            hardpointId: "port-head",
            category: HardpointCategoryEnum.UNKNOWN,
            types: [held.type],
            editable: true,
            swappable: true,
            stock: { id: "head", name: "Arbor MH1", ...held },
            slots: [],
          },
        ],
      },
    ],
  });

  const tab = (id: string) => COMPONENT_TABS.find((entry) => entry.id === id)!;

  const tabsShowing = (slots: LoadoutSlot[]) => {
    const fitting = useComponentFitting();
    fitting.learn(slots);
    const tree = fitting.resolve(slots, {});

    return COMPONENT_TABS.filter((entry) => fitting.hasSlots(tree, entry)).map(
      (entry) => entry.id,
    );
  };

  it("lists a mining arm's head on the weapons tab, with the mining lasers", () => {
    const mining = arm({
      type: "WeaponMining",
      scKey: "mining_laser_grin_arbor_s1",
    });

    expect(filedCategory(mining)).toBe(HardpointCategoryEnum.MINING_LASERS);
    expect(tabsShowing([mining])).toEqual(["weapons"]);
    expect(tab("weapons").categories).toContain(
      HardpointCategoryEnum.MINING_LASERS,
    );
  });

  it("lists a tractor arm's beam on the auxiliary tab", () => {
    expect(
      tabsShowing([
        arm({
          type: ComponentTypeEnum.TRACTOR_BEAM,
          scKey: "grin_tractorbeam_s2",
        }),
      ]),
    ).toEqual(["auxiliary"]);
  });
});

describe("docked vehicles", () => {
  const plant = (name: string, id: string): LoadoutSlot => ({
    name: "hardpoint_power_plant",
    hardpointId: `port-${id}`,
    category: HardpointCategoryEnum.POWERPLANT,
    types: ["PowerPlant"],
    editable: true,
    swappable: true,
    stock: { id, name, type: ComponentTypeEnum.POWER_PLANT },
    slots: [],
  });

  const tree = [
    plant("Caterpillar Plant", "ship"),
    {
      name: "hardpoint_docking_module",
      hardpointId: "port-dock",
      category: HardpointCategoryEnum.UNKNOWN,
      types: [],
      editable: false,
      docked: { name: "Command Module", slug: "drak-command-module" },
      slots: [plant("Bridge Plant", "bridge")],
    } as LoadoutSlot,
  ];

  const tab = (id: string) => COMPONENT_TABS.find((entry) => entry.id === id)!;

  it("lists a docked vehicle's parts on their tabs, named for the vehicle", () => {
    const fitting = useComponentFitting();
    fitting.learn(tree);
    const resolved = fitting.resolve(tree, {});

    const labels = fitting
      .groups(resolved, tab("powerPlants"))
      .flatMap((group) => group.slots)
      .map((slot) => slot.label);

    expect(labels).toHaveLength(2);
    expect(labels[1]).toMatch(/^Command Module · /);
    expect(labels[0]).not.toContain("Command Module");
  });
});

describe("knowledge", () => {
  const radarPort = {
    name: "hardpoint_radar",
    hardpointId: "port-radar",
    category: "radar",
    types: ["Radar"],
    editable: true,
    stock: { id: "stock-radar", name: "Stock Radar" },
    slots: [],
  } as unknown as LoadoutSlot;

  it("carries a picked part to a fitting that never saw the picker", () => {
    const picked = useComponentFitting();
    picked.learn([radarPort]);
    picked.learnOption("hardpoint_radar", {
      component: { id: "mauler", name: "Mauler Radar" },
      slots: [],
    } as never);
    const fitted = { hardpoint_radar: "mauler" };

    const reopened = useComponentFitting();
    reopened.learn([radarPort]);
    reopened.restore(picked.knowledge(fitted));

    const [slot] = reopened.resolve([radarPort], fitted);
    expect(slot.content?.name).toBe("Mauler Radar");
    expect(Object.keys(picked.knowledge(fitted).components)).toEqual([
      "mauler",
    ]);
  });
});
