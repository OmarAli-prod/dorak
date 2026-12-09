// Dorak "solid rubber" icon pipeline: geometry -> one evenodd compound path.
import paper from "paper";
import { PaperOffset } from "paperjs-offset";
import { writeFileSync, mkdirSync } from "node:fs";

paper.setup(new paper.Size(24, 24));
const { Path, Point } = paper;

const R = (x, y, w, h, r = 0) =>
  new Path.Rectangle({ point: [x, y], size: [w, h], radius: r, insert: false });
const C = (x, y, r) => new Path.Circle({ center: [x, y], radius: r, insert: false });
const S = (d, w, cap = "round") => {
  const p = new Path({ pathData: d, insert: false });
  return PaperOffset.offsetStroke(p, w / 2, { cap, join: "round", insert: false });
};
const round = (shape, r) =>
  PaperOffset.offset(PaperOffset.offset(shape, -r, { join: "round", insert: false }), r, {
    join: "round",
    insert: false,
  });
const P = (pts, r = 0) => {
  const p = new Path({ segments: pts, closed: true, insert: false });
  return r ? round(p, r) : p;
};
const U = (...s) => s.reduce((a, b) => a.unite(b, { insert: false }));
const sub = (a, ...s) => s.reduce((x, b) => x.subtract(b, { insert: false }), a);
const X = (a, b) => a.intersect(b, { insert: false });
const rot = (shape, deg, c = [12, 12]) => {
  const s = shape.clone({ insert: false });
  s.rotate(deg, new Point(c));
  return s;
};

const out = (shape, size) => {
  const d = shape.pathData.replace(/-?\d+\.\d+/g, (n) => String(+(+n).toFixed(2)));
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size} ${size}" fill="currentColor"><path fill-rule="evenodd" d="${d}"/></svg>`;
};

// ---- shared parts
const person = (cx) =>
  U(C(cx, 7.25, 4.25), round(X(C(cx, 22, 8), R(0, 0, 24, 21)), 1));
const badgeCut = C(17.5, 17.5, 6.25);
const badge = (minus) =>
  sub(
    C(17.5, 17.5, 4.75),
    R(14.75, 16.75, 5.5, 1.5, 0.75),
    ...(minus ? [] : [R(16.75, 14.75, 1.5, 5.5, 0.75)]),
  );
const star = () => {
  const pts = [];
  for (let i = 0; i < 10; i++) {
    const a = (-90 + i * 36) * (Math.PI / 180);
    const r = i % 2 ? 4.4 : 10.25;
    pts.push([12 + r * Math.cos(a), 12.75 + r * Math.sin(a)]);
  }
  return P(pts, 1);
};
const torch = () =>
  U(P([[5.5, 2.5], [18.5, 2.5], [15.5, 9], [8.5, 9]], 1), sub(R(8.5, 10.5, 7, 11, 1.75), R(11, 13, 2, 3.5, 1)));
const slash = (shape) => U(sub(shape, S("M3 3L21 21", 5)), S("M3.5 3.5L20.5 20.5", 2));

const icons24 = {
  grid: U(R(3, 3, 8, 8, 2.5), R(13, 3, 8, 8, 2.5), R(3, 13, 8, 8, 2.5), R(13, 13, 8, 8, 2.5)),
  "scan-frame": U(
    S("M3.25 8.75V6.25a3 3 0 0 1 3-3h2.5", 2.5),
    S("M15.25 3.25h2.5a3 3 0 0 1 3 3v2.5", 2.5),
    S("M20.75 15.25v2.5a3 3 0 0 1-3 3h-2.5", 2.5),
    S("M8.75 20.75h-2.5a3 3 0 0 1-3-3v-2.5", 2.5),
    R(7, 10.75, 10, 2.5, 1.25),
  ),
  gear: sub(
    round(U(C(12, 12, 7.25), ...[0, 45, 90, 135, 180, 225, 270, 315].map((a) => rot(R(10, 1.75, 4, 4.5, 0), a))), 0.75),
    C(12, 12, 3),
  ),
  person: person(12),
  "person-plus": U(sub(person(10), badgeCut), badge(false)),
  "person-minus": U(sub(person(10), badgeCut), badge(true)),
  bench: U(R(3, 13.5, 18, 3, 1.5), R(5.5, 15, 2.5, 6.5, 1), R(16, 15, 2.5, 6.5, 1), R(2, 6.25, 20, 2, 1), R(3.5, 3, 3, 8.5, 1.25), R(17.5, 3, 3, 8.5, 1.25)),
  pulldown: U(
    R(3, 3, 2.5, 18.5, 1),
    R(3, 3, 17, 2.5, 1.25),
    S("M15 5V9.5", 1.5),
    S("M9.25 13L11.25 10.75H18.75L20.75 13", 2.25),
    R(9, 17, 8.5, 2.5, 1.25),
    R(12, 18.5, 2.5, 3, 1),
  ),
  "squat-rack": U(R(6, 3, 2.5, 18, 1), R(15.5, 3, 2.5, 18, 1), R(4, 19, 6.5, 2.5, 1.25), R(13.5, 19, 6.5, 2.5, 1.25), R(2, 8, 20, 2, 1), R(2.5, 5, 3, 8, 1.25), R(18.5, 5, 3, 8, 1.25)),
  "shoulder-press": U(R(2, 4.25, 20, 2, 1), R(3, 1.75, 3, 7, 1.25), R(18, 1.75, 3, 7, 1.25), R(6, 10.5, 3, 8, 1.5), R(6, 15.5, 11, 3, 1.5), R(7, 17, 2.5, 4.5, 1), R(13.5, 17, 2.5, 4.5, 1)),
  dumbbell: U(R(2, 11, 20, 2, 1), R(5.25, 5.5, 3.5, 13, 1.5), R(15.25, 5.5, 3.5, 13, 1.5), R(1.75, 8, 2, 8, 1), R(20.25, 8, 2, 8, 1)),
  treadmill: U(R(2, 16.5, 17.5, 3.5, 1.75), S("M17 18L19.25 6", 2.75), R(13.5, 4, 8.5, 3, 1.5)),
  plate: sub(C(12, 12, 10), sub(C(12, 12, 7.5), C(12, 12, 6)), C(12, 12, 2.5)),
  play: P([[7.5, 4], [20.5, 12], [7.5, 20]], 2),
  check: S("M4.5 12.5L9.5 17.5L19.5 6.5", 3),
  star: star(),
  "star-hollow": sub(star(), PaperOffset.offset(star(), -2.25, { join: "round", insert: false })),
  flashlight: torch(),
  "flashlight-off": slash(torch()),
  hash: U(S("M9.75 3.5L8.25 20.5", 2.5), S("M15.75 3.5L14.25 20.5", 2.5), S("M4 9H20.5", 2.5), S("M3.5 15H20", 2.5)),
  refresh: U(
    (() => {
      const arc = new Path.Arc({ from: [12, 4.5], through: [4.5, 12], to: [19.5, 12], insert: false });
      return PaperOffset.offsetStroke(arc, 1.25, { cap: "round", join: "round", insert: false });
    })(),
    P([[11.5, 0.75], [17, 4.5], [11.5, 8.25]], 1),
  ),
  close: U(S("M6 6L18 18", 2.75), S("M18 6L6 18", 2.75)),
  "camera-off": slash(U(sub(U(R(2, 6.5, 20, 13.5, 3), R(8, 4, 8, 4, 1.5)), C(12, 13, 4)), C(12, 13, 2.25))),
  alert: sub(P([[12, 2.25], [22.25, 20.75], [1.75, 20.75]], 2.25), R(10.85, 8.25, 2.3, 7, 1.15), C(12, 17.6, 1.35)),
  info: sub(C(12, 12, 10), R(10.75, 10.5, 2.5, 7.5, 1.25), C(12, 7.25, 1.5)),
  sun: U(C(12, 12, 4.5), ...[0, 45, 90, 135, 180, 225, 270, 315].map((a) => rot(S("M12 2.25V5", 2.25), a))),
  moon: sub(C(11, 13, 8.75), C(16.75, 7.25, 6.75)),
  contrast: U(sub(C(12, 12, 10), C(12, 12, 7.5)), X(C(12, 12, 6), R(12, 0, 12, 24))),
  bell: U(
    round(U(X(C(12, 10.5, 6.75), R(0, 0, 24, 10.5)), R(5.25, 10.5, 13.5, 5, 0), R(3, 14.5, 18, 2.75, 1.375)), 0.75),
    C(12, 3.5, 1.75),
    X(C(12, 19, 2.75), R(0, 19, 24, 5)),
  ),
  "arrow-left": U(S("M20 12H4.5", 2.5), S("M10.5 5.5L4 12L10.5 18.5", 2.5)),
  magnifier: U(sub(C(10.25, 10.25, 7.75), C(10.25, 10.25, 4.75)), S("M16.25 16.25L20.75 20.75", 3)),
  disc: C(12, 12, 9.5),
  clock: sub(C(12, 12, 10), S("M12 6.5V12L15.75 14.25", 2.25)),
};

const icons16 = {
  ring: sub(C(8, 8, 6.5), C(8, 8, 4.25)),
  "ring-half": U(sub(C(8, 8, 6.5), C(8, 8, 4.75)), X(C(8, 8, 3.25), R(0, 0, 8, 16))),
  "plate-stack": U(R(1.5, 7.25, 13, 1.5, 0.75), R(3, 2, 2.5, 12, 1), R(7, 3.5, 2.5, 9, 1), R(11, 5, 2, 6, 0.75)),
};

const dir = process.argv[2] ?? "out";
mkdirSync(`${dir}/24`, { recursive: true });
mkdirSync(`${dir}/16`, { recursive: true });
for (const [n, s] of Object.entries(icons24)) writeFileSync(`${dir}/24/${n}.svg`, out(s, 24));
for (const [n, s] of Object.entries(icons16)) writeFileSync(`${dir}/16/${n}.svg`, out(s, 16));
console.log(Object.keys(icons24).length, Object.keys(icons16).length);
