import {
  AdditiveBlending,
  Box3,
  BufferGeometry,
  DoubleSide,
  Group,
  LineBasicMaterial,
  LineLoop,
  type Material,
  Mesh,
  type Object3D,
  Plane,
  ShaderMaterial,
  type SkinnedMesh,
  Vector3,
} from "three";

export const MATERIALIZE_SECONDS = 2.2;

// The part of the run the scan takes, and where the hull sets out after it.
const SCAN_END = 0.74;
const FILL_START = 0.28;

// How far past either end of the ship a plane starts and stops, as a share of
// its length.
const OVERSHOOT = 0.03;

const SCAN_COLOR = "#6699c7";

const ease = (value: number) => {
  const x = Math.max(0, Math.min(1, value));

  return x < 0.5 ? 2 * x * x : 1 - (2 - 2 * x) ** 2 / 2;
};

// How far along the ship the scan and the hull behind it are, from 0 at the
// nose to 1 at the tail, at a point in the run.
export const materializeProgress = (time: number) => ({
  scan: ease(time / SCAN_END),
  fill: ease((time - FILL_START) / (1 - FILL_START)),
});

const meshMaterial = (
  bounds: Box3,
  scan: { value: number },
  fill: { value: number },
) =>
  new ShaderMaterial({
    side: DoubleSide,
    forceSinglePass: true,
    transparent: true,
    depthWrite: false,
    blending: AdditiveBlending,
    uniforms: {
      scan,
      fill,
      center: { value: bounds.getCenter(new Vector3()) },
      reach: { value: (bounds.max.z - bounds.min.z) / 2 || 1 },
    },
    vertexShader: `
      varying vec3 vWorld;
      varying vec3 vView;
      void main() {
        vec4 world = modelMatrix * vec4(position, 1.0);
        vec4 view = viewMatrix * world;
        vWorld = world.xyz;
        vView = view.xyz;
        gl_Position = projectionMatrix * view;
      }
    `,
    fragmentShader: `
      uniform float scan;
      uniform float fill;
      uniform float reach;
      uniform vec3 center;
      varying vec3 vWorld;
      varying vec3 vView;
      float line(float value) {
        return 1.0 - smoothstep(0.0, 1.3, abs(fract(value - 0.5) - 0.5) / fwidth(value));
      }
      void main() {
        vec3 at = (vWorld - center) / reach * 36.0;
        float lines = max(line(at.z), max(line(at.y), line(at.x)) * 0.6);
        vec3 normal = normalize(cross(dFdx(vView), dFdy(vView)));
        float rim = pow(1.0 - abs(dot(normal, normalize(-vView))), 2.0);
        if (vWorld.z > scan || vWorld.z <= fill) discard;
        float glow = exp(-(scan - vWorld.z) / reach * 34.0);
        vec3 color = mix(vec3(0.26, 0.55, 0.79), vec3(0.85, 0.94, 1.0), glow);
        gl_FragColor = vec4(color * (lines * 0.14 + rim * 0.1 + glow * 0.28), 1.0);
      }
    `,
  });

const scanFrame = ({ min, max }: Box3) =>
  new LineLoop(
    new BufferGeometry().setFromPoints([
      new Vector3(min.x, min.y, 0),
      new Vector3(max.x, min.y, 0),
      new Vector3(max.x, max.y, 0),
      new Vector3(min.x, max.y, 0),
    ]),
    new LineBasicMaterial({
      color: SCAN_COLOR,
      transparent: true,
      depthWrite: false,
      blending: AdditiveBlending,
    }),
  );

const isHull = (node: Object3D): node is Mesh =>
  (node as Mesh).isMesh &&
  !(node as SkinnedMesh).isSkinnedMesh &&
  !node.userData.wire &&
  !node.userData.overlay &&
  !node.userData.depth;

// A ship built up from nose to tail: a scan passes along it, leaving a mesh of
// light that the hull then fills. The renderer has to clip by material.
export const buildMaterialize = (scene: Object3D) => {
  scene.updateMatrixWorld(true);

  const bounds = new Box3().setFromObject(scene);
  const length = bounds.max.z - bounds.min.z;
  const placed = (amount: number) =>
    bounds.min.z - length * OVERSHOOT + amount * length * (1 + 2 * OVERSHOOT);

  const scan = { value: placed(0) };
  const fill = { value: placed(0) };
  const clip = new Plane(new Vector3(0, 0, -1), fill.value);
  const clipped = new Set<Material>();

  const ghostMaterial = meshMaterial(bounds, scan, fill);
  const frame = scanFrame(bounds);
  const ghosts: { ghost: Mesh; hull: Mesh }[] = [];

  // Beside the model rather than in it, where the model's own walks over its
  // parts would paint and measure these too.
  const root = new Group();

  scene.traverse((node) => {
    if (!isHull(node)) return;

    const ghost = new Mesh(node.geometry, ghostMaterial);
    ghost.matrixAutoUpdate = false;
    ghosts.push({ ghost, hull: node });
    root.add(ghost);
  });
  root.add(frame);

  // Every frame, as parts land and change material while it runs.
  const clipAll = () =>
    scene.traverse((node) => {
      const { material } = node as Mesh;
      if (!material) return;

      for (const entry of Array.isArray(material) ? material : [material]) {
        if (entry.clippingPlanes?.[0] === clip) continue;

        entry.clippingPlanes = [clip];
        clipped.add(entry);
      }
    });

  const update = (time: number) => {
    const progress = materializeProgress(time);
    scan.value = placed(progress.scan);
    fill.value = placed(progress.fill);
    clip.constant = fill.value;

    frame.position.z = scan.value;
    frame.visible = progress.scan > 0 && progress.scan < 1;

    for (const { ghost, hull } of ghosts) {
      ghost.matrix.copy(hull.matrixWorld);
      ghost.matrixWorldNeedsUpdate = true;
    }

    clipAll();
  };

  const finish = () => {
    clipAll();
    for (const material of clipped) material.clippingPlanes = null;
    clipped.clear();
    root.removeFromParent();
    ghostMaterial.dispose();
    frame.geometry.dispose();
    frame.material.dispose();
  };

  update(0);

  return { root, update, finish };
};

export type Materialize = ReturnType<typeof buildMaterialize>;
