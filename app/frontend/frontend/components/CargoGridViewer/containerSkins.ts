import {
  BoxGeometry,
  Color,
  Mesh,
  MeshStandardMaterial,
  SRGBColorSpace,
  TextureLoader,
} from "three";

type Face = "top" | "side" | "end";

type Faces = Record<Face, string>;

// Each size's looks by name, the plain one "default" and any other named after
// the commodity it carries, read from `<size>-<look>-<face>.webp`.
export const groupSkins = (files: Record<string, string>) => {
  const skins: Record<number, Record<string, Partial<Faces>>> = {};

  for (const [path, url] of Object.entries(files)) {
    const match = /(\d+)-(.+)-(top|side|end)\.webp$/.exec(path);
    if (!match) continue;

    const [, size, look, face] = match;
    ((skins[Number(size)] ??= {})[look] ??= {})[face as Face] = url;
  }

  const complete: Record<number, Record<string, Faces>> = {};
  for (const [size, looks] of Object.entries(skins)) {
    for (const [look, faces] of Object.entries(looks)) {
      if (!faces.top || !faces.side || !faces.end) continue;

      (complete[Number(size)] ??= {})[look] = faces as Faces;
    }
  }

  return complete;
};

const SKINS = groupSkins(
  import.meta.glob<string>("@/images/containers/*.webp", {
    eager: true,
    import: "default",
    query: "?url",
  }),
);

const hash = (text: string) => {
  let value = 7;
  for (let i = 0; i < text.length; i++) {
    value = (value * 31 + text.charCodeAt(i)) >>> 0;
  }

  return value;
};

// The commodity's own look where the container has one, or else any of its
// size's: always the same one for the same container.
export const pickLook = (looks: string[], key: string, commodity?: string) => {
  if (commodity && looks.includes(commodity)) return commodity;

  return [...looks].sort()[hash(key) % looks.length];
};

// Until its picture is in, a face is as dark as the container.
const FACE_COLOR = "#1e2124";

const materials = new Map<string, MeshStandardMaterial>();

// Kept for the page's life, as a camera reset would otherwise load every
// picture again.
const faceMaterial = (url: string) => {
  let material = materials.get(url);

  if (!material) {
    const created = new MeshStandardMaterial({
      color: FACE_COLOR,
      roughness: 0.85,
    });
    new TextureLoader().load(url, (map) => {
      map.colorSpace = SRGBColorSpace;
      map.anisotropy = 4;
      created.map = map;
      // The viewer's light is dim for pictures this dark.
      created.emissiveMap = map;
      created.emissive = new Color("#ffffff");
      created.emissiveIntensity = 0.9;
      created.color = new Color("#ffffff");
      created.needsUpdate = true;
    });
    materials.set(url, created);
    material = created;
  }

  return material;
};

// A container as it looks in the game, or nothing for a size without
// pictures. Lengthwise along X, as its top and side are drawn.
export const buildSkinnedContainer = (
  size: number,
  [x, y, z]: [number, number, number],
  key: string,
  commodity?: string,
) => {
  const looks = SKINS[size];
  if (!looks) return undefined;

  const faces = looks[pickLook(Object.keys(looks), key, commodity)];
  const turned = z > x;
  const [top, side, end] = [faces.top, faces.side, faces.end].map(faceMaterial);

  // Two faces to a draw rather than one: the box is what large loads and weak
  // devices get.
  const geometry = new BoxGeometry(Math.max(x, z), y, Math.min(x, z));
  geometry.clearGroups();
  [0, 1, 2].forEach((pair) => geometry.addGroup(pair * 12, 12, pair));

  const mesh = new Mesh(geometry, [end, top, side]);
  if (turned) mesh.rotation.y = Math.PI / 2;

  return mesh;
};
