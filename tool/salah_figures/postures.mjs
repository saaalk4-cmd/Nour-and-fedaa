// The child's skeleton in each posture. Child space: x forward, y up, z to the side near the viewer.
const TOP = 0, SKIN = 1, LEGS = 2;
const deg = Math.PI / 180;
export const R = 0.145;
const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const colours = ['#1BAE9C', '#FFBE3C', '#F3E9DA', '#ffffff', '#4A2E22', '#E4DCF2', '#C9583C', '#F2C35B'].map(rgb);

const both = (f) => [f(1), f(-1)].flat();
const c = (a, b, ra, rb, mat, group, k, kind = 0) => ({ a, b, ra, rb, mat, group, k, kind });

const add = (p, q, t = 1) => [p[0] + q[0] * t, p[1] + q[1] * t, p[2] + q[2] * t];
const cross = (p, q) => [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]];
const unit = p => { const l = Math.hypot(...p); return p.map(x => x / l); };

// an open hand: from the wrist along [dir], the palm looking to [palm]; the thumb on the inner side
function openHand(wrist, dir, palm, s, spread) {
  const d = unit(dir), l = unit(cross(d, palm)).map(x => x * (unit(cross(d, palm))[2] * s > 0 ? 1 : -1)); // outwards
  const H = (a, b, ra, rb) => c(a, b, ra, rb, SKIN, 2, .012);
  return [
    ...[-.013, .013].map(o => H(add(wrist, l, o * .8), add(add(wrist, d, .050), l, o * 1.15), .024, .0205)),
    ...[-1.5, -.5, .5, 1.5].map(i => {
      const root = add(add(wrist, d, .058), l, i * .0165);
      return H(root, add(add(root, d, i === 1.5 ? .036 : .046), l, i * .0165 * spread), .0135, .0115);
    }),
    H(add(add(wrist, d, .016), l, -.024), add(add(wrist, d, .050), l, -.052), .0145, .012),
  ];
}

function body({ hem, hip, knee, ankle, pelvis, chest, shoulder, elbow, wrist, hand, palm, spread = 0, feet, head, tilt, mat, yaw = -24, pitch = 14 }) {
  const at = (v, s) => [v[0], v[1], v[2] * s];
  let prims = [
    c(pelvis, chest, .108, .100, TOP, 0, .05),
    ...(hem ? both(s => [c([pelvis[0], pelvis[1] - .035, .034 * s], [hem[0], hem[1], .040 * s], .104, .112, TOP, 0, .03, 1)]) : []),
    ...both(s => [
      c([chest[0], chest[1], 0], at(shoulder, s), .085, .056, TOP, 0, .05),
      c(at(shoulder, s), at(elbow, s), .056, .049, TOP, 0, .04),
      c(at(elbow, s), at(wrist, s), .049, .045, TOP, 0, .03),
      c(at(hip, s), at(knee, s), .080, .064, LEGS, 1, .04),
      c(at(knee, s), at(ankle, s), .064, .050, LEGS, 1, .03),
      ...openHand(at(wrist, s), at(hand, s), at(palm, s), s, spread),
    ]),
    ...feet.map(([a, b, ra, rb]) => c(a, b, ra, rb, SKIN, 2, .012)),
    c(chest, head, .05, .05, SKIN, 3, .0), // the neck
  ];
  const up = [Math.sin(tilt * deg), Math.cos(tilt * deg), 0], fwd = [Math.cos(tilt * deg), -Math.sin(tilt * deg), 0];
  // he looks to the left of the picture
  const m = v => [-v[0], v[1], v[2]];
  prims = prims.map(q => ({ ...q, a: m(q.a), b: m(q.b) }));
  const scene = { prims, colours, head: m(head), up: m(up), fwd: m(fwd), R, yaw: yaw * deg, pitch: pitch * deg, mat: [mat[0], mat[1], -mat[2]] };
  // the frame: everything, centred, with a small margin
  const cy = Math.cos(scene.yaw), sy = Math.sin(scene.yaw), cp = Math.cos(scene.pitch), sp = Math.sin(scene.pitch);
  const right = [cy, 0, -sy], top = [-sy * sp, cp, -cy * sp];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  let u0 = 9, u1 = -9, v0 = 9, v1 = -9;
  const see = (p, r) => { const u = dot(p, right), v = dot(p, top); u0 = Math.min(u0, u - r); u1 = Math.max(u1, u + r); v0 = Math.min(v0, v - r); v1 = Math.max(v1, v + r); };
  for (const q of prims) { see(q.a, q.ra); see(q.b, q.rb); }
  see(scene.head, R * 1.12);
  for (const i of [-1, 1]) for (const j of [-1, 1]) see([scene.mat[2] + i * mat[0], -.02, j * mat[1]], 0);
  const u = (u0 + u1) / 2, v = (v0 + v1) / 2;
  scene.zoom = 0.93 / Math.max((u1 - u0) / 2, (v1 - v0) / 2);
  scene.centre = [0, 1, 2].map(i => right[i] * u + top[i] * v);
  return scene;
}

const flat = (x, z) => [[[x, .034, z], [x + .085, .028, z * 1.12], .036, .029]];

export const postures = {
  // the opening takbir: the hands raised, the palms forward
  takbir: body({
    ankle: [0, .085, .062], knee: [.004, .225, .062], hip: [0, .385, .056],
    pelvis: [0, .420, 0], hem: [0, .285, 0], chest: [0, .620, 0],
    shoulder: [0, .612, .108], elbow: [.020, .520, .205], wrist: [.060, .645, .205], hand: [.05, 1, .05], palm: [1, 0, 0],
    feet: [...flat(-.012, .062), ...flat(-.012, -.062)],
    head: [.012, .835, 0], tilt: 8, mat: [.27, .200, .05], yaw: -46, pitch: 9,
  }),
  // the back level, the head level with it, the hands on the knees with their fingers apart
  ruku: body({
    ankle: [0, .085, .062], knee: [.008, .225, .062], hip: [-.02, .39, .056],
    pelvis: [-.022, .425, 0], hem: [-.012, .315, 0], chest: [.235, .440, 0],
    shoulder: [.232, .428, .105], elbow: [.190, .366, .160], wrist: [.118, .300, .122], hand: [-.34, -.92, -.20], palm: [-1, .3, 0], spread: .7,
    feet: [...flat(-.012, .062), ...flat(-.012, -.062)],
    head: [.440, .425, 0], tilt: 90, mat: [.345, .185, .145],
  }),
  // forehead, nose, two hands, two knees, the toes of both feet; the elbows off the ground
  sujood: body({
    knee: [0, .066, .072], hip: [-.012, .235, .056], ankle: [-.175, .066, .060],
    pelvis: [-.010, .272, 0], hem: [-.006, .172, 0], chest: [.215, .200, 0],
    shoulder: [.215, .196, .110], elbow: [.178, .135, .208], wrist: [.275, .050, .200], hand: [1, -.22, -.04], palm: [-.2, -1, 0],
    feet: both(s => [
      [[-.212, .112, .060 * s], [-.207, .038, .060 * s], .031, .030],
      [[-.207, .038, .060 * s], [-.178, .024, .060 * s], .030, .023],
    ]),
    head: [.375, .150, 0], tilt: 105, mat: [.40, .245, .090],
  }),
  // sitting between the two prostrations: the hands on the thighs, the right foot upright
  juloos: body({
    knee: [.135, .066, .085], hip: [-.045, .165, .056], ankle: [-.075, .064, .050],
    pelvis: [-.050, .195, 0], chest: [-.030, .405, 0],
    shoulder: [-.028, .395, .108], elbow: [-.020, .275, .165], wrist: [.052, .205, .118], hand: [.86, -.46, -.16], palm: [-.46, -.86, 0],
    feet: [
      [[-.085, .040, .050], [-.170, .030, .035], .034, .028],
      [[-.110, .110, -.060], [-.105, .036, -.060], .031, .030],
      [[-.105, .036, -.060], [-.076, .024, -.060], .030, .023],
    ],
    head: [-.012, .620, 0], tilt: 12, mat: [.30, .190, .035],
  }),
};
