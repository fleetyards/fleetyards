import {
  Box3,
  type Object3D,
  OrthographicCamera,
  type Scene,
  Vector3,
  type WebGLRenderer,
  WebGLRenderTarget,
} from "three";

export type BlueprintView = "top" | "side" | "front" | "rear";

export const BLUEPRINT_VIEWS: BlueprintView[] = [
  "top",
  "side",
  "front",
  "rear",
];

// Where a mount sits on a view, from its left and top edges, as a share of the
// view's width and height.
export type BlueprintPoint = [x: number, y: number];

export interface BlueprintCapture {
  url: string;
  points: Record<string, BlueprintPoint>;
}

export type BlueprintCaptures = Record<BlueprintView, BlueprintCapture>;

// Holos keep the game's frame: the length on z with the nose towards -Z, up on
// +Y and starboard on +X. Each view looks along one axis and turns so it reads
// like the fleetchart image of the same name -- the nose to the left on the
// top and side views, starboard on the left seen from the front.
const VIEW_AXES: Record<BlueprintView, { eye: Vector3; up: Vector3 }> = {
  top: { eye: new Vector3(0, 1, 0), up: new Vector3(1, 0, 0) },
  side: { eye: new Vector3(-1, 0, 0), up: new Vector3(0, 1, 0) },
  front: { eye: new Vector3(0, 0, -1), up: new Vector3(0, 1, 0) },
  rear: { eye: new Vector3(0, 0, 1), up: new Vector3(0, 1, 0) },
};

// The longest side of a captured view, in pixels.
const CAPTURE_SIZE = 2048;

// A camera looking at the box along the view's axis, its frustum cut exactly
// to the box, so the picture's edges are the ship's.
export const blueprintCamera = (box: Box3, view: BlueprintView) => {
  const { eye, up } = VIEW_AXES[view];
  const center = box.getCenter(new Vector3());
  const size = box.getSize(new Vector3());
  const right = new Vector3().crossVectors(eye.clone().negate(), up);

  const extent = (axis: Vector3) =>
    Math.abs(axis.x) * size.x +
    Math.abs(axis.y) * size.y +
    Math.abs(axis.z) * size.z;

  const width = extent(right);
  const height = extent(up);
  const depth = extent(eye);

  const camera = new OrthographicCamera(
    -width / 2,
    width / 2,
    height / 2,
    -height / 2,
    0.01,
    depth * 2 + 1,
  );
  camera.position.copy(center).addScaledVector(eye, depth + 0.5);
  camera.up.copy(up);
  camera.lookAt(center);
  camera.updateProjectionMatrix();
  camera.updateMatrixWorld(true);

  return { camera, width, height };
};

// Every mount under the root, by its id, as seen through the camera.
export const projectMounts = (
  root: Object3D,
  camera: OrthographicCamera,
): Record<string, BlueprintPoint> => {
  const points: Record<string, BlueprintPoint> = {};
  const position = new Vector3();

  root.updateMatrixWorld(true);
  root.traverse((object) => {
    const id = object.userData?.mountId;
    if (typeof id !== "string") return;

    object.getWorldPosition(position).project(camera);
    points[id] = [(position.x + 1) / 2, (1 - position.y) / 2];
  });

  return points;
};

export type BlueprintLocalPoint = [x: number, y: number, z: number];

// Places given in the model's own frame -- where a part the hull mesh draws
// itself sits, which has no mount to read -- as seen through the camera.
export const projectPoints = (
  root: Object3D,
  camera: OrthographicCamera,
  points: Record<string, BlueprintLocalPoint>,
): Record<string, BlueprintPoint> => {
  const position = new Vector3();

  root.updateMatrixWorld(true);

  return Object.fromEntries(
    Object.entries(points).map(([id, point]) => {
      position.fromArray(point).applyMatrix4(root.matrixWorld).project(camera);

      return [id, [(position.x + 1) / 2, (1 - position.y) / 2]];
    }),
  );
};

const isAncestor = (candidate: Object3D, object: Object3D) => {
  for (
    let current: Object3D | null = object;
    current;
    current = current.parent
  ) {
    if (current === candidate) return true;
  }

  return false;
};

// Draws the model alone -- no sky, grid or backdrop -- on a transparent
// background, then puts the scene back as it was.
const renderModelOnly = (
  renderer: WebGLRenderer,
  scene: Scene,
  root: Object3D,
  camera: OrthographicCamera,
  width: number,
  height: number,
) => {
  const hidden = scene.children.filter(
    (child) =>
      child.visible &&
      !isAncestor(child, root) &&
      !(child as { isLight?: boolean }).isLight,
  );
  const background = scene.background;
  const fog = scene.fog;
  const previousTarget = renderer.getRenderTarget();
  const clearAlpha = renderer.getClearAlpha();

  const target = new WebGLRenderTarget(width, height);

  hidden.forEach((child) => (child.visible = false));
  scene.background = null;
  scene.fog = null;

  try {
    renderer.setClearAlpha(0);
    renderer.setRenderTarget(target);
    renderer.clear();
    renderer.render(scene, camera);

    const pixels = new Uint8Array(width * height * 4);
    renderer.readRenderTargetPixels(target, 0, 0, width, height, pixels);

    return pixels;
  } finally {
    renderer.setRenderTarget(previousTarget);
    renderer.setClearAlpha(clearAlpha);
    scene.background = background;
    scene.fog = fog;
    hidden.forEach((child) => (child.visible = true));
    target.dispose();
  }
};

// three only converts to sRGB when it draws to the screen; a render target
// holds linear values, which read as far too dark once shown as a picture.
const SRGB = Uint8Array.from({ length: 256 }, (_, value) => {
  const linear = value / 255;
  const encoded =
    linear <= 0.0031308
      ? linear * 12.92
      : 1.055 * Math.pow(linear, 1 / 2.4) - 0.055;

  return Math.round(Math.min(1, Math.max(0, encoded)) * 255);
});

export const encodeSrgb = (pixels: Uint8Array) => {
  for (let index = 0; index < pixels.length; index += 4) {
    pixels[index] = SRGB[pixels[index]];
    pixels[index + 1] = SRGB[pixels[index + 1]];
    pixels[index + 2] = SRGB[pixels[index + 2]];
  }

  return pixels;
};

// WebGL reads bottom row first; a canvas wants the top row first.
const pixelsToUrl = (pixels: Uint8Array, width: number, height: number) => {
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d");
  if (!context) return "";

  const image = context.createImageData(width, height);
  const row = width * 4;
  for (let y = 0; y < height; y += 1) {
    image.data.set(
      pixels.subarray((height - 1 - y) * row, (height - y) * row),
      y * row,
    );
  }
  context.putImageData(image, 0, 0);

  return canvas.toDataURL("image/png");
};

export const captureSize = (width: number, height: number) => {
  const scale = CAPTURE_SIZE / Math.max(width, height, Number.EPSILON);

  return {
    width: Math.max(1, Math.round(width * scale)),
    height: Math.max(1, Math.round(height * scale)),
  };
};

// The four orthographic views of the model with the mounts on each, drawn one
// after another through the viewer's own renderer.
export const renderBlueprintViews = (
  renderer: WebGLRenderer,
  scene: Scene,
  root: Object3D,
  points: Record<string, BlueprintLocalPoint> = {},
): BlueprintCaptures => {
  const box = new Box3().setFromObject(root);

  return Object.fromEntries(
    BLUEPRINT_VIEWS.map((view) => {
      const { camera, width, height } = blueprintCamera(box, view);
      const size = captureSize(width, height);
      const pixels = renderModelOnly(
        renderer,
        scene,
        root,
        camera,
        size.width,
        size.height,
      );

      return [
        view,
        {
          url: pixelsToUrl(encodeSrgb(pixels), size.width, size.height),
          points: {
            ...projectMounts(root, camera),
            ...projectPoints(root, camera, points),
          },
        },
      ];
    }),
  ) as BlueprintCaptures;
};
