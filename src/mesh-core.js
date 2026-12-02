/**
 * Shared watertight 3D procedural vehicle mesh kernel.
 * Right-handed glTF 2.0 / WebGL convention: +Y up, +Z front, +X right.
 * All meshes enforce outward triangle winding and non-overlapping directional UVs.
 */

export const BASE_MATERIALS = {
  body_paint: {
    name: 'BodyPaint',
    baseColor: [0.20, 0.70, 0.66, 1.0],
    metallic: 0.36,
    roughness: 0.20,
    emissive: [0, 0, 0],
    washable: true,
    category: 'paint',
  },
  secondary_paint: {
    name: 'SecondaryPaint',
    baseColor: [0.95, 0.95, 0.92, 1.0],
    metallic: 0.14,
    roughness: 0.22,
    emissive: [0, 0, 0],
    washable: true,
    category: 'roof',
  },
  accent_paint: {
    name: 'AccentPaint',
    baseColor: [0.92, 0.72, 0.16, 1.0],
    metallic: 0.18,
    roughness: 0.28,
    emissive: [0, 0, 0],
    washable: true,
    category: 'paint',
  },
  trim_matte: {
    name: 'TrimMatte',
    baseColor: [0.10, 0.11, 0.13, 1.0],
    metallic: 0.05,
    roughness: 0.76,
    emissive: [0, 0, 0],
    washable: true,
    category: 'trim',
  },
  interior_dark: {
    name: 'InteriorDark',
    baseColor: [0.06, 0.065, 0.075, 1.0],
    metallic: 0.02,
    roughness: 0.85,
    emissive: [0, 0, 0],
    washable: false,
    category: 'interior',
  },
  inner_well: {
    name: 'InnerWell',
    baseColor: [0.035, 0.04, 0.045, 1.0],
    metallic: 0.0,
    roughness: 0.96,
    emissive: [0, 0, 0],
    washable: false,
    category: 'interior',
  },
  glass: {
    name: 'Glass',
    baseColor: [0.05, 0.095, 0.14, 0.88],
    metallic: 0.24,
    roughness: 0.04,
    emissive: [0, 0, 0],
    washable: true,
    category: 'glass',
  },
  chrome: {
    name: 'Chrome',
    baseColor: [0.85, 0.87, 0.90, 1.0],
    metallic: 0.92,
    roughness: 0.14,
    emissive: [0, 0, 0],
    washable: true,
    category: 'chrome',
  },
  metal_dark: {
    name: 'MetalDark',
    baseColor: [0.24, 0.26, 0.29, 1.0],
    metallic: 0.75,
    roughness: 0.36,
    emissive: [0, 0, 0],
    washable: true,
    category: 'chrome',
  },
  tire_rubber: {
    name: 'TireRubber',
    baseColor: [0.075, 0.08, 0.09, 1.0],
    metallic: 0.02,
    roughness: 0.86,
    emissive: [0, 0, 0],
    washable: true,
    category: 'wheel',
  },
  rim_alloy: {
    name: 'RimAlloy',
    baseColor: [0.78, 0.80, 0.84, 1.0],
    metallic: 0.86,
    roughness: 0.20,
    emissive: [0, 0, 0],
    washable: true,
    category: 'wheel',
  },
  brake_disc: {
    name: 'BrakeDisc',
    baseColor: [0.48, 0.50, 0.54, 1.0],
    metallic: 0.82,
    roughness: 0.34,
    emissive: [0, 0, 0],
    washable: false,
    category: 'wheel',
  },
  brake_caliper: {
    name: 'BrakeCaliper',
    baseColor: [0.85, 0.15, 0.13, 1.0],
    metallic: 0.25,
    roughness: 0.32,
    emissive: [0, 0, 0],
    washable: false,
    category: 'wheel',
  },
  headlight_lens: {
    name: 'HeadlightLens',
    baseColor: [0.96, 0.98, 1.0, 1.0],
    metallic: 0.12,
    roughness: 0.07,
    emissive: [0.86, 0.92, 1.0],
    washable: true,
    category: 'light',
  },
  headlight_halo: {
    name: 'HeadlightHalo',
    baseColor: [1.0, 0.97, 0.88, 1.0],
    metallic: 0.0,
    roughness: 0.1,
    emissive: [1.0, 0.95, 0.80],
    washable: false,
    category: 'light',
  },
  taillight_red: {
    name: 'TaillightRed',
    baseColor: [0.90, 0.08, 0.10, 1.0],
    metallic: 0.14,
    roughness: 0.12,
    emissive: [0.68, 0.04, 0.05],
    washable: true,
    category: 'light',
  },
  taillight_amber: {
    name: 'TaillightAmber',
    baseColor: [0.98, 0.56, 0.06, 1.0],
    metallic: 0.10,
    roughness: 0.16,
    emissive: [0.62, 0.30, 0.02],
    washable: true,
    category: 'light',
  },
  siren_blue: {
    name: 'SirenBlue',
    baseColor: [0.12, 0.45, 0.98, 1.0],
    metallic: 0.15,
    roughness: 0.12,
    emissive: [0.15, 0.48, 0.95],
    washable: true,
    category: 'light',
  },
  plate_yellow: {
    name: 'PlateYellow',
    baseColor: [0.96, 0.82, 0.18, 1.0],
    metallic: 0.05,
    roughness: 0.34,
    emissive: [0, 0, 0],
    washable: true,
    category: 'plate',
  },
  plate_white: {
    name: 'PlateWhite',
    baseColor: [0.94, 0.95, 0.93, 1.0],
    metallic: 0.05,
    roughness: 0.34,
    emissive: [0, 0, 0],
    washable: true,
    category: 'plate',
  },
  plate_text: {
    name: 'PlateText',
    baseColor: [0.06, 0.22, 0.11, 1.0],
    metallic: 0.05,
    roughness: 0.42,
    emissive: [0, 0, 0],
    washable: false,
    category: 'plate',
  },
  cargo_wood: {
    name: 'CargoWood',
    baseColor: [0.68, 0.50, 0.32, 1.0],
    metallic: 0.02,
    roughness: 0.72,
    emissive: [0, 0, 0],
    washable: true,
    category: 'prop',
  },
};

export const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smoothstep = (e0, e1, x) => {
  const t = clamp((x - e0) / (e1 - e0), 0, 1);
  return t * t * (3 - 2 * t);
};

export function createMaterialSet(overrides = {}) {
  const mats = {};
  for (const [k, v] of Object.entries(BASE_MATERIALS)) {
    mats[k] = {
      ...v,
      baseColor: [...v.baseColor],
      emissive: [...v.emissive],
      ...(overrides[k] || {}),
    };
    if (overrides[k]?.baseColor) mats[k].baseColor = [...overrides[k].baseColor];
    if (overrides[k]?.emissive) mats[k].emissive = [...overrides[k].emissive];
  }
  return mats;
}

export class MeshBuilder {
  constructor(name, material, translation = [0, 0, 0], rotation = [0, 0, 0]) {
    this.name = name;
    this.material = material;
    this.translation = translation;
    this.rotation = rotation;
    this.positions = [];
    this.normals = [];
    this.uvs = [];
    this.indices = [];
  }

  addVertex(x, y, z, u = 0.5, v = 0.5, nx = 0, ny = 1, nz = 0) {
    const idx = this.positions.length / 3;
    this.positions.push(x, y, z);
    this.normals.push(nx, ny, nz);
    this.uvs.push(u, v);
    return idx;
  }

  addTri(a, b, c) {
    this.indices.push(a, b, c);
  }

  addQuad(a, b, c, d) {
    this.indices.push(a, b, c, a, c, d);
  }

  addFlatQuad(p0, p1, p2, p3, uv0 = [0, 0], uv1 = [1, 0], uv2 = [1, 1], uv3 = [0, 1]) {
    const ux = p1[0] - p0[0], uy = p1[1] - p0[1], uz = p1[2] - p0[2];
    const vx = p2[0] - p0[0], vy = p2[1] - p0[1], vz = p2[2] - p0[2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
    const len = Math.hypot(nx, ny, nz) || 1;
    nx /= len; ny /= len; nz /= len;
    const i0 = this.addVertex(p0[0], p0[1], p0[2], uv0[0], uv0[1], nx, ny, nz);
    const i1 = this.addVertex(p1[0], p1[1], p1[2], uv1[0], uv1[1], nx, ny, nz);
    const i2 = this.addVertex(p2[0], p2[1], p2[2], uv2[0], uv2[1], nx, ny, nz);
    const i3 = this.addVertex(p3[0], p3[1], p3[2], uv3[0], uv3[1], nx, ny, nz);
    this.addQuad(i0, i1, i2, i3);
  }

  addSmoothGrid(grid, flip = false) {
    const nu = grid.length, nv = grid[0].length;
    const baseIdx = this.positions.length / 3;
    const idxMap = [];
    for (let i = 0; i < nu; i++) {
      idxMap[i] = [];
      for (let j = 0; j < nv; j++) {
        const pt = grid[i][j];
        idxMap[i][j] = this.addVertex(pt[0], pt[1], pt[2], pt[3] ?? 0.5, pt[4] ?? 0.5, 0, 1, 0);
      }
    }
    const accum = new Float32Array(nu * nv * 3);
    const addFace = (a, b, c) => {
      this.indices.push(a, b, c);
      const ax = this.positions[b * 3] - this.positions[a * 3];
      const ay = this.positions[b * 3 + 1] - this.positions[a * 3 + 1];
      const az = this.positions[b * 3 + 2] - this.positions[a * 3 + 2];
      const bx = this.positions[c * 3] - this.positions[a * 3];
      const by = this.positions[c * 3 + 1] - this.positions[a * 3 + 1];
      const bz = this.positions[c * 3 + 2] - this.positions[a * 3 + 2];
      const nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
      for (const idx of [a, b, c]) {
        const local = (idx - baseIdx) * 3;
        accum[local] += nx; accum[local + 1] += ny; accum[local + 2] += nz;
      }
    };
    for (let i = 0; i < nu - 1; i++) {
      for (let j = 0; j < nv - 1; j++) {
        const p00 = idxMap[i][j], p10 = idxMap[i + 1][j], p11 = idxMap[i + 1][j + 1], p01 = idxMap[i][j + 1];
        if (!flip) { addFace(p00, p10, p11); addFace(p00, p11, p01); }
        else { addFace(p00, p11, p10); addFace(p00, p01, p11); }
      }
    }
    for (let k = 0; k < nu * nv; k++) {
      const len = Math.hypot(accum[k * 3], accum[k * 3 + 1], accum[k * 3 + 2]) || 1;
      const g = (baseIdx + k) * 3;
      this.normals[g] = accum[k * 3] / len;
      this.normals[g + 1] = accum[k * 3 + 1] / len;
      this.normals[g + 2] = accum[k * 3 + 2] / len;
    }
  }

  addBox(cx, cy, cz, hx, hy, hz, uvRect = [0.5, 0.5, 0.6, 0.6], rotX = 0, rotY = 0, rotZ = 0) {
    const corners = [
      [-hx,-hy,-hz],[hx,-hy,-hz],[hx,hy,-hz],[-hx,hy,-hz],
      [-hx,-hy,hz],[hx,-hy,hz],[hx,hy,hz],[-hx,hy,hz],
    ];
    const cX = Math.cos(rotX), sX = Math.sin(rotX);
    const cY = Math.cos(rotY), sY = Math.sin(rotY);
    const cZ = Math.cos(rotZ), sZ = Math.sin(rotZ);
    const pts = corners.map(([x, y, z]) => {
      const x1 = x * cZ - y * sZ, y1 = x * sZ + y * cZ;
      const y2 = y1 * cX - z * sX, z2 = y1 * sX + z * cX;
      const x3 = x1 * cY + z2 * sY, z3 = -x1 * sY + z2 * cY;
      return [cx + x3, cy + y2, cz + z3];
    });
    const [u0, v0, u1, v1] = uvRect;
    for (const [a, b, c, d] of [[4,5,6,7],[1,0,3,2],[5,1,2,6],[0,4,7,3],[7,6,2,3],[0,1,5,4]]) {
      this.addFlatQuad(pts[a], pts[b], pts[c], pts[d], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
    }
  }

  /**
   * Adds a beveled/chamfered prism (for sleek hoods, lights, spoilers, cargo boxes).
   */
  addChamferBox(cx, cy, cz, hx, hy, hz, bevel = 0.015, uvRect = [0.5, 0.5, 0.7, 0.7], rotX = 0, rotY = 0, rotZ = 0) {
    const b = Math.min(bevel, hx * 0.4, hy * 0.4, hz * 0.4);
    if (b < 1e-4) { this.addBox(cx, cy, cz, hx, hy, hz, uvRect, rotX, rotY, rotZ); return; }
    // Build 3-tier vertical profile (-hy, -hy+b, +hy-b, +hy) with inset bevels
    const cX = Math.cos(rotX), sX = Math.sin(rotX);
    const cY = Math.cos(rotY), sY = Math.sin(rotY);
    const cZ = Math.cos(rotZ), sZ = Math.sin(rotZ);
    const xform = ([x, y, z]) => {
      const x1 = x * cZ - y * sZ, y1 = x * sZ + y * cZ;
      const y2 = y1 * cX - z * sX, z2 = y1 * sX + z * cX;
      const x3 = x1 * cY + z2 * sY, z3 = -x1 * sY + z2 * cY;
      return [cx + x3, cy + y2, cz + z3];
    };
    const [u0, v0, u1, v1] = uvRect;
    const rings = [
      [-hy,     hx - b, hz - b],
      [-hy + b, hx,     hz    ],
      [ hy - b, hx,     hz    ],
      [ hy,     hx - b, hz - b],
    ];
    const loopPts = rings.map(([y, rx, rz]) => [
      xform([-rx, y,  rz]),
      xform([ rx, y,  rz]),
      xform([ rx, y, -rz]),
      xform([-rx, y, -rz]),
    ]);
    for (let r = 0; r < rings.length - 1; r++) {
      for (let k = 0; k < 4; k++) {
        const kn = (k + 1) % 4;
        this.addFlatQuad(loopPts[r][k], loopPts[r][kn], loopPts[r + 1][kn], loopPts[r + 1][k], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
      }
    }
    // Bottom & top caps
    this.addFlatQuad(loopPts[0][3], loopPts[0][2], loopPts[0][1], loopPts[0][0], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
    this.addFlatQuad(loopPts[3][0], loopPts[3][1], loopPts[3][2], loopPts[3][3], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
  }

  addCylinder(cx, cy, cz, r1, r2, length, segs = 24, axis = 'x', uvRect = [0.5, 0.5, 0.7, 0.7], cap1 = true, cap2 = true, rotY = 0) {
    const half = length * 0.5, ring1 = [], ring2 = [];
    const cosY = Math.cos(rotY), sinY = Math.sin(rotY);
    const rotVecY = ([vx, vy, vz]) => rotY ? [vx * cosY + vz * sinY, vy, -vx * sinY + vz * cosY] : [vx, vy, vz];
    const toLocal = (a, b, ax) => axis === 'x' ? rotVecY([ax, a, b]) : axis === 'y' ? rotVecY([a, ax, b]) : rotVecY([a, b, ax]);
    const toWorld = (a, b, ax) => { const [lx, ly, lz] = toLocal(a, b, ax); return [cx + lx, cy + ly, cz + lz]; };
    const [u0, v0, u1, v1] = uvRect;
    const slope = (r1 - r2) / (length || 1);
    for (let i = 0; i <= segs; i++) {
      const ang = (i / segs) * Math.PI * 2, ca = Math.cos(ang), sa = Math.sin(ang);
      const p1 = toWorld(ca * r1, sa * r1, -half), p2 = toWorld(ca * r2, sa * r2, half);
      let n1 = toLocal(ca, sa, slope);
      const nl = Math.hypot(n1[0], n1[1], n1[2]) || 1;
      n1 = [n1[0] / nl, n1[1] / nl, n1[2] / nl];
      const u = lerp(u0, u1, i / segs);
      ring1.push(this.addVertex(p1[0], p1[1], p1[2], u, v0, n1[0], n1[1], n1[2]));
      ring2.push(this.addVertex(p2[0], p2[1], p2[2], u, v1, n1[0], n1[1], n1[2]));
    }
    for (let i = 0; i < segs; i++) this.addQuad(ring1[i], ring1[i + 1], ring2[i + 1], ring2[i]);
    if (cap1 && r1 > 1e-5) {
      const cPos = toWorld(0, 0, -half), nCap = rotVecY(axis === 'x' ? [-1,0,0] : axis === 'y' ? [0,-1,0] : [0,0,-1]);
      const cIdx = this.addVertex(cPos[0], cPos[1], cPos[2], (u0+u1)*0.5, (v0+v1)*0.5, nCap[0], nCap[1], nCap[2]);
      const capRing = [];
      for (let i = 0; i <= segs; i++) {
        const ang = (i / segs) * Math.PI * 2, p = toWorld(Math.cos(ang) * r1, Math.sin(ang) * r1, -half);
        capRing.push(this.addVertex(p[0], p[1], p[2], lerp(u0,u1,0.5+0.5*Math.cos(ang)), lerp(v0,v1,0.5+0.5*Math.sin(ang)), nCap[0], nCap[1], nCap[2]));
      }
      for (let i = 0; i < segs; i++) this.addTri(cIdx, capRing[i + 1], capRing[i]);
    }
    if (cap2 && r2 > 1e-5) {
      const cPos = toWorld(0, 0, half), nCap = rotVecY(axis === 'x' ? [1,0,0] : axis === 'y' ? [0,1,0] : [0,0,1]);
      const cIdx = this.addVertex(cPos[0], cPos[1], cPos[2], (u0+u1)*0.5, (v0+v1)*0.5, nCap[0], nCap[1], nCap[2]);
      const capRing = [];
      for (let i = 0; i <= segs; i++) {
        const ang = (i / segs) * Math.PI * 2, p = toWorld(Math.cos(ang) * r2, Math.sin(ang) * r2, half);
        capRing.push(this.addVertex(p[0], p[1], p[2], lerp(u0,u1,0.5+0.5*Math.cos(ang)), lerp(v0,v1,0.5+0.5*Math.sin(ang)), nCap[0], nCap[1], nCap[2]));
      }
      for (let i = 0; i < segs; i++) this.addTri(cIdx, capRing[i], capRing[i + 1]);
    }
  }

  addConnectingBeam(pA, pB, hx, hz, uvRect = [0.2, 0.2, 0.4, 0.4]) {
    const rA = [[pA[0]-hx,pA[1],pA[2]-hz],[pA[0]+hx,pA[1],pA[2]-hz],[pA[0]+hx,pA[1],pA[2]+hz],[pA[0]-hx,pA[1],pA[2]+hz]];
    const rB = [[pB[0]-hx,pB[1],pB[2]-hz],[pB[0]+hx,pB[1],pB[2]-hz],[pB[0]+hx,pB[1],pB[2]+hz],[pB[0]-hx,pB[1],pB[2]+hz]];
    const [u0, v0, u1, v1] = uvRect;
    for (let k = 0; k < 4; k++) {
      const n = (k + 1) % 4;
      this.addFlatQuad(rA[n], rA[k], rB[k], rB[n], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
    }
    this.addFlatQuad(rA[0], rA[1], rA[2], rA[3], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
    this.addFlatQuad(rB[3], rB[2], rB[1], rB[0], [u0, v0], [u1, v0], [u1, v1], [u0, v1]);
  }

  build() {
    if (this.indices.length === 0) return null;
    return {
      name: this.name,
      material: this.material,
      translation: this.translation,
      rotation: this.rotation,
      positions: new Float32Array(this.positions),
      normals: new Float32Array(this.normals),
      uvs: new Float32Array(this.uvs),
      indices: new Uint32Array(this.indices),
    };
  }
}

/**
 * Helper to manage a dictionary of MeshBuilders keyed by [partName:material].
 */
export class VehicleAssembler {
  constructor(id, name, jpName, materials) {
    this.id = id;
    this.name = name;
    this.jpName = jpName;
    this.materials = materials;
    this.builders = new Map();
    this.extraParts = [];
  }

  part(name, material) {
    const key = `${name}::${material}`;
    if (!this.builders.has(key)) {
      this.builders.set(key, new MeshBuilder(name, material));
    }
    return this.builders.get(key);
  }

  addPart(builtPart) {
    if (builtPart) this.extraParts.push(builtPart);
  }

  finalize() {
    const parts = [];
    for (const mb of this.builders.values()) {
      const built = mb.build();
      if (built) parts.push(built);
    }
    for (const p of this.extraParts) parts.push(p);

    // Ensure glass renders after opaque parts
    parts.sort((a, b) => (a.material === 'glass' ? 1 : 0) - (b.material === 'glass' ? 1 : 0));

    let vertices = 0, triangles = 0;
    for (const p of parts) {
      vertices += p.positions.length / 3;
      triangles += p.indices.length / 3;
    }
    return {
      id: this.id,
      name: this.name,
      jpName: this.jpName,
      materials: this.materials,
      parts,
      stats: { partCount: parts.length, vertices, triangles },
    };
  }
}

/**
 * Generates a detailed 4-part wheel centered at local (0,0,0), outer face +X.
 */
export function buildWheelAssembly(suffix, tx, ty, tz, isLeft, opts = {}) {
  const {
    tireR = 0.305,
    rimR = 0.200,
    tireW = 0.185,
    spokes = 5,
    twinSpokes = true,
    deepDish = false,
    caliperColor = true,
    treadGrooves = false,
  } = opts;

  const rot = isLeft ? [0, Math.PI, 0] : [0, 0, 0];
  const centerY = treadGrooves ? ty + 0.008 : ty;
  const tire = new MeshBuilder(`WheelTire_${suffix}`, 'tire_rubber', [tx, centerY, tz], rot);
  const rim = new MeshBuilder(`WheelRim_${suffix}`, 'rim_alloy', [tx, centerY, tz], rot);
  const disc = new MeshBuilder(`BrakeDisc_${suffix}`, 'brake_disc', [tx, centerY, tz], rot);
  const caliper = new MeshBuilder(`BrakeCaliper_${suffix}`, 'brake_caliper', [tx, centerY, tz], rot);

  const hw = tireW * 0.5;
  const rIn = rimR - 0.006;
  const rMid = lerp(rimR, tireR, 0.52);
  const rOut = tireR;
  const tProf = [
    [-hw * 0.84, rIn],
    [-hw * 1.00, rMid],
    [-hw * 0.93, rOut * 0.96],
    [-hw * 0.75, rOut],
    [ hw * 0.75, rOut],
    [ hw * 0.93, rOut * 0.96],
    [ hw * 1.00, rMid],
    [ hw * 0.84, rIn],
  ];
  const radSegs = 36;
  const tGrid = [];
  for (let i = 0; i <= radSegs; i++) {
    const ang = (i / radSegs) * Math.PI * 2;
    const c = Math.cos(ang), s = Math.sin(ang);
    const col = [];
    for (let j = 0; j < tProf.length; j++) {
      const lug = (treadGrooves && (j === 3 || j === 4) && i % 2 === 0) ? 0.008 : 0;
      const r = tProf[j][1] + lug;
      col.push([tProf[j][0], c * r, s * r, isLeft ? 0.65 : 0.25, 0.12]);
    }
    tGrid.push(col);
  }
  tire.addSmoothGrid(tGrid, false);

  // Rim barrel
  const rProf = [
    [-hw * 0.78, rimR - 0.008],
    [-hw * 0.78, rimR + 0.004],
    [ hw * 0.76, rimR + 0.004],
    [ hw * 0.82, rimR + 0.012],
    [ hw * 0.82, rimR - 0.010],
    [ hw * (deepDish ? 0.20 : 0.60), rimR - 0.018],
  ];
  const rGrid = [];
  for (let i = 0; i <= 32; i++) {
    const ang = (i / 32) * Math.PI * 2;
    const c = Math.cos(ang), s = Math.sin(ang);
    const col = [];
    for (let j = 0; j < rProf.length; j++) {
      col.push([rProf[j][0], c * rProf[j][1], s * rProf[j][1], isLeft ? 0.65 : 0.25, 0.12]);
    }
    rGrid.push(col);
  }
  rim.addSmoothGrid(rGrid, false);

  const hubX = deepDish ? -0.02 : 0.032;
  rim.addCylinder(hubX, 0, 0, rimR * 0.34, rimR * 0.28, 0.055, 20, 'x', [0.5, 0.5, 0.6, 0.6]);
  rim.addCylinder(hubX + 0.03, 0, 0, rimR * 0.17, rimR * 0.15, 0.018, 16, 'x', [0.5, 0.5, 0.6, 0.6]);

  const spokeOffsets = twinSpokes ? [-0.14, 0.14] : [0];
  const spokeR = rimR * 0.60;
  const spokeLen = rimR * 0.36;
  for (let k = 0; k < spokes; k++) {
    const bAng = (k / spokes) * Math.PI * 2;
    for (const off of spokeOffsets) {
      const ang = bAng + off;
      rim.addBox(hubX + 0.015, Math.cos(ang) * spokeR, Math.sin(ang) * spokeR, 0.012, spokeLen, twinSpokes ? 0.013 : 0.018, [0.5, 0.5, 0.6, 0.6], ang, 0, deepDish ? -0.22 : -0.10);
    }
    const lugAng = bAng + Math.PI / spokes;
    rim.addCylinder(hubX + 0.022, Math.cos(lugAng) * (rimR * 0.22), Math.sin(lugAng) * (rimR * 0.22), 0.008, 0.007, 0.016, 8, 'x');
  }

  disc.addCylinder(-0.022, 0, 0, rimR * 0.85, rimR * 0.85, 0.024, 28, 'x');
  const out = [tire.build(), rim.build(), disc.build()];
  if (caliperColor) {
    caliper.addBox(-0.012, rimR * 0.44, -rimR * 0.52, 0.026, rimR * 0.25, rimR * 0.18, [0.5, 0.5, 0.6, 0.6], 0.65, 0, 0);
    out.push(caliper.build());
  }
  return out.filter(Boolean);
}

/**
 * Builds a watertight cabin greenhouse (pillars, rubber window seals, interior seats/dash, glass)
 * with guaranteed overlap at A/B/C pillars, tailgate sill, and roof header — ZERO gaps!
 */
export function buildWatertightCabin(asm, cfg) {
  const {
    zCowl, yCowl, wCowl,
    zRoofF, zRoofR, yRoof, wRoof,
    zTail, yTail, wTail,
    wSideBelt,
    pillarMat = 'body_paint',
    roofMat = 'secondary_paint',
    bPillarZ = null,
    cPillarHalfZ = 0.13,
    rearGlass = true,
    rearWiper = true,
    roofCrown = 0.032,
    roofSpoiler = true,
    roofRails = false,
    spoilerMat = roofMat,
    interiorFloorY = 0.45,
    windshieldBow = 0.04,
  } = cfg;

  const paint = asm.part('BodyShell', pillarMat);
  const roof = asm.part('RoofCap', roofMat);
  const trim = asm.part('TrimMatte', 'trim_matte');
  const glass = asm.part('WindowsGlass', 'glass');
  const interior = asm.part('CabinInterior', 'interior_dark');
  const chrome = asm.part('ChromeAccents', 'chrome');

  // 1. Solid dark interior cabin core (dashboard, steering wheel, seats, rear parcel shelf)
  const cabCenterZ = (zCowl + zTail) * 0.5;
  const cabHalfLen = Math.max(0.25, (zCowl - zTail) * 0.44);
  interior.addBox(0, interiorFloorY, cabCenterZ, Math.min(wCowl, wSideBelt) - 0.11, 0.04, cabHalfLen, [0.4, 0.4, 0.5, 0.5]);
  // Dashboard cowl
  interior.addChamferBox(0, yCowl - 0.08, zCowl - 0.14, wCowl - 0.10, 0.11, 0.14, 0.02);
  // Steering wheel
  interior.addCylinder(0.28, yCowl - 0.02, zCowl - 0.25, 0.13, 0.13, 0.025, 18, 'z');
  // Front two bucket seats + headrests
  for (const sx of [-0.26, 0.26]) {
    const seatZ = lerp(zCowl, zTail, 0.42);
    interior.addChamferBox(sx, interiorFloorY + 0.16, seatZ, 0.18, 0.12, 0.19, 0.02);
    interior.addChamferBox(sx, interiorFloorY + 0.40, seatZ - 0.13, 0.17, 0.24, 0.07, 0.02, [0.4, 0.4, 0.5, 0.5], -0.15, 0, 0);
    interior.addChamferBox(sx, interiorFloorY + 0.67, seatZ - 0.16, 0.09, 0.075, 0.05, 0.015);
  }
  // Rear bench or bulkhead + parcel shelf (blocks seeing through rear/under-glass)
  if (zCowl - zTail > 1.35) {
    const rSeatZ = lerp(zCowl, zTail, 0.78);
    interior.addChamferBox(0, interiorFloorY + 0.16, rSeatZ, wTail - 0.14, 0.12, 0.18, 0.02);
    interior.addChamferBox(0, interiorFloorY + 0.39, rSeatZ - 0.13, wTail - 0.14, 0.22, 0.07, 0.02, [0.4, 0.4, 0.5, 0.5], -0.14, 0, 0);
  }
  // Rear sill / parcel shelf sealing behind rear window bottom
  interior.addBox(0, yTail - 0.04, zTail + 0.14, wTail - 0.09, 0.05, 0.14);

  // 2. Pillars & Beltline Frame (overlapping roof and beltline cleanly, tucked inside body corners)
  for (const sign of [-1, 1]) {
    // A-Pillar
    paint.addConnectingBeam(
      [sign * (wCowl - 0.045), yCowl - 0.02, zCowl - 0.02],
      [sign * (wRoof - 0.032), yRoof + 0.01, zRoofF],
      0.042, 0.052, [0.15, 0.3, 0.3, 0.45]
    );
    // C-Pillar (back edge aligned at zTail so zero corner ear protrudes past curved rear fascia)
    const cHalfZ = Math.min(cPillarHalfZ, 0.11);
    paint.addConnectingBeam(
      [sign * (wTail - 0.068), yTail - 0.02, zTail + cHalfZ],
      [sign * (wRoof - 0.036), yRoof + 0.01, zRoofR + cHalfZ * 0.85],
      0.038, cHalfZ, [0.15, 0.3, 0.3, 0.45]
    );
    // Beltline sill cap & matte rubber gasket tucked cleanly inside A-to-C pillars (no rear overhang)
    const sillFrontZ = zCowl - 0.04;
    const sillBackZ = zTail + 0.18;
    const sillMidZ = (sillFrontZ + sillBackZ) * 0.5;
    const sillHalfL = Math.max(0.15, (sillFrontZ - sillBackZ) * 0.5);
    paint.addBox(sign * (wSideBelt - 0.056), yCowl - 0.01, sillMidZ, 0.045, 0.026, sillHalfL, [0.1, 0.35, 0.4, 0.42]);

    // Matte rubber window sill trim along side window base
    trim.addBox(sign * (wSideBelt - 0.024), yCowl + 0.012, sillMidZ, 0.018, 0.014, sillHalfL);

    // Optional B-pillar (and quarter pillar if long cabin)
    if (bPillarZ !== null) {
      const bt = clamp((zCowl - bPillarZ) / (zCowl - zTail), 0, 1);
      const bBotW = lerp(wCowl, wTail, bt) - 0.04;
      const bTopW = wRoof - 0.032;
      trim.addConnectingBeam([sign * bBotW, yCowl - 0.01, bPillarZ], [sign * bTopW, yRoof + 0.01, bPillarZ - 0.02], 0.028, 0.055);
    }
  }

  // 3. Watertight Window Perimeter Rubber Seals (front & rear)
  // Front windshield bottom & top gaskets
  trim.addBox(0, yCowl + 0.005, zCowl - 0.005, wCowl - 0.04, 0.018, 0.035);
  trim.addBox(0, yRoof - 0.005, zRoofF, wRoof - 0.03, 0.018, 0.035);
  // Rear window bottom & top gaskets + side gaskets inside C-pillars
  if (rearGlass) {
    trim.addBox(0, yTail + 0.005, zTail + 0.008, wTail - 0.04, 0.022, 0.042);
    trim.addBox(0, yRoof - 0.008, zRoofR, wRoof - 0.03, 0.022, 0.042);
    for (const sign of [-1, 1]) {
      trim.addConnectingBeam(
        [sign * (wTail - 0.088), yTail - 0.005, zTail + 0.01],
        [sign * (wRoof - 0.075), yRoof + 0.005, zRoofR],
        0.024, 0.026
      );
    }
  }

  // 4. Roof Cap + Side Drip Rails + Optional Spoiler & Roof Rails
  const roofGrid = [];
  const zRoofFrontLip = zRoofF + 0.055;
  const zRoofRearLip = zRoofR - (roofSpoiler ? 0.085 : 0.045);
  const rzList = [
    zRoofFrontLip,
    lerp(zRoofFrontLip, zRoofRearLip, 0.14),
    lerp(zRoofFrontLip, zRoofRearLip, 0.45),
    lerp(zRoofFrontLip, zRoofRearLip, 0.78),
    zRoofRearLip,
  ];
  for (let i = 0; i < rzList.length; i++) {
    const z = rzList[i];
    const zn = i / (rzList.length - 1);
    const hw = (wRoof + 0.012) * (i === 0 || i === rzList.length - 1 ? 0.96 : 1.0);
    const col = [];
    for (let j = 0; j <= 12; j++) {
      const t = j / 12, xn = (t - 0.5) * 2;
      const y = yRoof + 0.018 + (1 - xn * xn) * roofCrown + Math.sin(zn * Math.PI) * 0.014 - Math.pow(Math.abs(xn), 6) * 0.020;
      col.push([xn * hw, y, z, lerp(0.08, 0.45, t), lerp(0.74, 0.96, zn)]);
    }
    roofGrid.push(col);
  }
  roof.addSmoothGrid(roofGrid, true);
  // Roof underside seal & side headers so zero underside gap
  const roofMidZ = (zRoofFrontLip + zRoofRearLip) * 0.5;
  const roofHalfL = (zRoofFrontLip - zRoofRearLip) * 0.5;
  roof.addBox(0, yRoof - 0.004, roofMidZ, wRoof - 0.01, 0.020, roofHalfL - 0.01, [0.1, 0.75, 0.4, 0.9]);
  for (const sign of [-1, 1]) {
    roof.addBox(sign * (wRoof - 0.015), yRoof + 0.008, roofMidZ, 0.025, 0.022, roofHalfL, [0.1, 0.76, 0.4, 0.92]);
  }
  if (roofSpoiler) {
    const sp = asm.part('RoofSpoiler', spoilerMat);
    sp.addChamferBox(0, yRoof + 0.020, zRoofRearLip - 0.03, wRoof - 0.025, 0.022, 0.065, 0.012, [0.1, 0.9, 0.45, 0.96], 0.10, 0, 0);
  }
  if (roofRails) {
    for (const sign of [-1, 1]) {
      const rx = sign * (wRoof * 0.75);
      const railL = Math.max(0.5, roofHalfL * 1.45);
      chrome.addCylinder(rx, yRoof + 0.082, roofMidZ, 0.017, 0.017, railL, 12, 'z');
      for (const frac of [-0.42, 0, 0.42]) {
        chrome.addBox(rx, yRoof + 0.048, roofMidZ + frac * railL, 0.017, 0.032, 0.042);
      }
    }
  }

  // 5. Watertight Glass Panels (overlapping deeply into pillars, seals & headers)
  // Front windshield
  const wsGrid = [];
  for (let i = 0; i <= 5; i++) {
    const v = i / 5;
    const y = lerp(yCowl - 0.012, yRoof + 0.012, v);
    const zB = lerp(zCowl, zRoofF, v);
    const hw = lerp(wCowl - 0.022, wRoof - 0.018, v);
    const col = [];
    for (let j = 0; j <= 10; j++) {
      const t = j / 10, xn = (t - 0.5) * 2;
      col.push([xn * hw, y, zB + (1 - xn * xn) * windshieldBow, lerp(0.55, 0.92, t), lerp(0.52, 0.70, v)]);
    }
    wsGrid.push(col);
  }
  glass.addSmoothGrid(wsGrid, true);

  // Side windows (continuously spanning behind A, B, and C pillars)
  for (const sign of [-1, 1]) {
    const sideGrid = [];
    const nZ = 6;
    for (let i = 0; i <= nZ; i++) {
      const u = i / nZ;
      const zBot = lerp(zCowl - 0.02, zTail + 0.02, u);
      const zTop = lerp(zRoofF + 0.01, zRoofR - 0.01, u);
      const xBot = sign * (lerp(wCowl, wTail, u) - 0.038);
      const xTop = sign * (wRoof - 0.035);
      const col = [];
      for (let j = 0; j <= 4; j++) {
        const v = j / 4;
        col.push([lerp(xBot, xTop, v), lerp(yCowl - 0.01, yRoof + 0.01, v), lerp(zBot, zTop, v), sign > 0 ? lerp(0.10, 0.42, u) : lerp(0.90, 0.58, u), lerp(0.32, 0.45, v)]);
      }
      sideGrid.push(col);
    }
    glass.addSmoothGrid(sideGrid, sign < 0);
  }

  // Rear window (tightly seated into C-pillars, bottom tailgate sill & top roof header!)
  if (rearGlass) {
    const rwGrid = [];
    for (let i = 0; i <= 5; i++) {
      const v = i / 5;
      const y = lerp(yTail - 0.015, yRoof + 0.015, v);
      const zB = lerp(zTail, zRoofR, v);
      // Extend laterally 2.5cm inside C-pillar inner edge (w - 0.045) so zero side gap!
      const hw = lerp(wTail - 0.030, wRoof - 0.025, v);
      const col = [];
      for (let j = 0; j <= 10; j++) {
        const t = j / 10, xn = (t - 0.5) * 2;
        col.push([xn * hw, y, zB - (1 - xn * xn) * 0.022, lerp(0.56, 0.92, t), lerp(0.84, 0.96, v)]);
      }
      rwGrid.push(col);
    }
    glass.addSmoothGrid(rwGrid, false);
    if (rearWiper) {
      trim.addBox(0.06, yTail + 0.035, zTail - 0.018, 0.16, 0.012, 0.012, [0.7, 0.85, 0.8, 0.9], 0, 0, 0.08);
    }
  }

  // Front wipers
  trim.addBox(-0.22, yCowl + 0.018, zCowl + 0.025, 0.21, 0.011, 0.013, [0.65, 0.55, 0.75, 0.6], 0.1, 0.06, -0.06);
  trim.addBox( 0.22, yCowl + 0.018, zCowl + 0.025, 0.21, 0.011, 0.013, [0.65, 0.55, 0.75, 0.6], 0.1, -0.06, -0.06);
}

/**
 * Adds authentic Japanese license plate (yellow for Kei, white for regular/commercial).
 */
export function addJapaneseLicensePlate(asm, x, y, z, isRear = false, isKei = false, rotX = 0) {
  const bgMat = isKei ? 'plate_yellow' : 'plate_white';
  const bg = asm.part('LicensePlates', bgMat);
  const mark = asm.part('LicensePlateMarks', 'plate_text');
  const dir = isRear ? -1 : 1;
  bg.addChamferBox(x, y, z, 0.165, 0.080, 0.008, 0.003, [0.68, 0.54, 0.80, 0.62], rotX, 0, 0);
  mark.addBox(x, y + 0.032, z + dir * 0.009, 0.078, 0.011, 0.002, [0.68, 0.54, 0.80, 0.62], rotX, 0, 0);
  mark.addBox(x, y - 0.016, z + dir * 0.009, 0.118, 0.025, 0.002, [0.68, 0.54, 0.80, 0.62], rotX, 0, 0);
}

/**
 * Adds a pair of symmetric side mirrors mounted on door/A-pillar corners.
 */
export function addSideMirrors(asm, xDoor, yMirror, zMirror, capMat = 'secondary_paint', size = 1.0) {
  const trim = asm.part('TrimMatte', 'trim_matte');
  const cap = asm.part('MirrorCaps', capMat);
  for (const sign of [-1, 1]) {
    trim.addBox(sign * (xDoor + 0.035 * size), yMirror - 0.03 * size, zMirror + 0.03 * size, 0.055 * size, 0.016 * size, 0.020 * size, [0.15, 0.32, 0.2, 0.38], 0, 0, sign * 0.30);
    trim.addBox(sign * (xDoor + 0.105 * size), yMirror, zMirror - 0.022 * size, 0.068 * size, 0.040 * size, 0.014 * size, [0.15, 0.32, 0.2, 0.38], 0, sign * -0.18, 0);
    cap.addChamferBox(sign * (xDoor + 0.108 * size), yMirror + 0.004 * size, zMirror, 0.072 * size, 0.044 * size, 0.048 * size, 0.012 * size, [0.2, 0.8, 0.3, 0.9], 0, sign * -0.18, 0);
  }
}

/**
 * Adds a detailed round or rectangular headlight pair with housing, bezel, halo, and lens.
 */
export function addHeadlightPair(asm, xOff, y, z, opts = {}) {
  const { round = true, r = 0.085, w = 0.11, h = 0.052, rotY = 0.24 } = opts;
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const halo = asm.part('HeadlightHalos', 'headlight_halo');
  const lens = asm.part('HeadlightLenses', 'headlight_lens');

  for (const sign of [-1, 1]) {
    const ry = sign * rotY;
    const x = sign * xOff;
    if (round) {
      trim.addCylinder(x, y, z, r, r, 0.052, 24, 'z', [0.6, 0.6, 0.7, 0.7], true, true, ry);
      chrome.addCylinder(x + Math.sin(ry) * 0.018, y, z + Math.cos(ry) * 0.018, r * 1.06, r * 1.06, 0.020, 26, 'z', [0.6, 0.6, 0.7, 0.7], true, true, ry);
      halo.addCylinder(x + Math.sin(ry) * 0.023, y, z + Math.cos(ry) * 0.023, r * 0.90, r * 0.90, 0.014, 24, 'z', [0.5, 0.5, 0.7, 0.7], true, true, ry);
      lens.addCylinder(x + Math.sin(ry) * 0.028, y, z + Math.cos(ry) * 0.028, r * 0.62, r * 0.56, 0.016, 22, 'z', [0.5, 0.5, 0.7, 0.7], true, true, ry);
    } else {
      trim.addChamferBox(x, y, z, w + 0.012, h + 0.012, 0.028, 0.008, [0.6, 0.6, 0.7, 0.7], 0, ry, 0);
      chrome.addChamferBox(x + Math.sin(ry) * 0.012, y, z + Math.cos(ry) * 0.012, w + 0.006, h + 0.006, 0.020, 0.006, [0.6, 0.6, 0.7, 0.7], 0, ry, 0);
      lens.addChamferBox(x + Math.sin(ry) * 0.020, y, z + Math.cos(ry) * 0.020, w * 0.88, h * 0.78, 0.016, 0.006, [0.5, 0.5, 0.7, 0.7], 0, ry, 0);
      halo.addBox(x + Math.sin(ry) * 0.026, y - h * 0.55, z + Math.cos(ry) * 0.026, w * 0.84, 0.009, 0.008, [0.5, 0.5, 0.7, 0.7], 0, ry, 0);
    }
  }
}

/**
 * Adds carved wheel arches + dark wheel well liners for 2 axles.
 */
export function buildWheelArchesAndWells(asm, specs) {
  const { frontAxleZ, rearAxleZ, wheelY, archR, halfW, sillY, flareMat = 'trim_matte', trackX = halfW - 0.06, flareOut = 0.048 } = specs;
  const flare = asm.part('WheelArchFlares', flareMat);
  const well = asm.part('WheelWells', 'inner_well');
  const axles = [frontAxleZ, rearAxleZ].filter((a) => a !== null && a !== undefined && a > -50);

  for (const ax of axles) {
    for (const sign of [-1, 1]) {
      // Flare lip extending down to sillY
      const segs = 22;
      const rIn = archR - 0.004;
      const rOut = archR + 0.056;
      const xIn = sign * (halfW - 0.032);
      const xOut = sign * (halfW + flareOut);
      const minAng = Math.asin(clamp((sillY - wheelY) / rIn, -0.14, 0.72));
      const maxAng = Math.PI - minAng;
      const grid = [];
      for (let i = 0; i <= segs; i++) {
        const ang = lerp(minAng, maxAng, i / segs);
        const c = Math.cos(ang), s = Math.sin(ang);
        const zIn = ax + c * rIn, yIn = wheelY + s * rIn;
        const zOut = ax + c * rOut, yOut = wheelY + s * rOut;
        const u = 0.25 + 0.1 * (i / segs);
        grid.push([[xIn, yIn, zIn, u, 0.12], [xOut, yIn, zIn, u, 0.16], [xOut, yOut, zOut, u, 0.20], [xIn, yOut, zOut, u, 0.24]]);
      }
      flare.addSmoothGrid(grid, sign < 0);

      // Inner dark wheel well ceiling + backing disc
      const xTub = sign * Math.max(0.42, trackX - 0.16);
      const xEdge = sign * (halfW - 0.015);
      const rWell = archR - 0.008;
      const wGrid = [];
      for (let i = 0; i <= 16; i++) {
        const ang = (i / 16) * Math.PI;
        const z = ax + Math.cos(ang) * rWell;
        const y = wheelY + Math.sin(ang) * rWell;
        wGrid.push([[xTub, y, z, 0.5, 0.5], [xEdge, y, z, 0.5, 0.5]]);
      }
      well.addSmoothGrid(wGrid, sign < 0);
      const cIdx = well.addVertex(xTub, wheelY, ax, 0.5, 0.5, sign, 0, 0);
      const ring = [];
      for (let i = 0; i <= 16; i++) {
        const ang = (i / 16) * Math.PI;
        ring.push(well.addVertex(xTub, wheelY + Math.sin(ang) * rWell, ax + Math.cos(ang) * rWell, 0.5, 0.5, sign, 0, 0));
      }
      for (let i = 0; i < 16; i++) well.addTri(cIdx, sign > 0 ? ring[i + 1] : ring[i], sign > 0 ? ring[i] : ring[i + 1]);
    }
  }
}

/**
 * Helper to compute bottom height of a side skin over two wheel arches.
 */
export function archCutoutBottomY(z, sillY, frontAxleZ, rearAxleZ, wheelY, archR, zFrontEnd = Infinity, zRearEnd = -Infinity) {
  let y = sillY;
  if (z > zFrontEnd - 0.22) y += 0.04 * smoothstep(zFrontEnd - 0.22, zFrontEnd, z);
  if (z < zRearEnd + 0.22) y += 0.04 * smoothstep(zRearEnd + 0.22, zRearEnd, z);
  const df = Math.abs(z - frontAxleZ);
  if (df < archR) y = Math.max(y, wheelY + Math.sqrt(Math.max(0, archR * archR - df * df)));
  const dr = Math.abs(z - rearAxleZ);
  if (dr < archR) y = Math.max(y, wheelY + Math.sqrt(Math.max(0, archR * archR - dr * dr)));
  return y;
}

/**
 * Generates sorted Z stations spanning [zRear, zFront] with dense wheel-arch sampling.
 */
export function buildAxleZStations(zFront, zRear, frontAxleZ, rearAxleZ, archR, extraZs = []) {
  const zs = new Set([zFront, zRear, ...extraZs]);
  for (const ax of [frontAxleZ, rearAxleZ]) {
    for (let i = 0; i <= 16; i++) {
      const z = Number((ax + Math.cos((i / 16) * Math.PI) * archR).toFixed(4));
      if (z <= zFront && z >= zRear) zs.add(z);
    }
  }
  return Array.from(zs).sort((a, b) => b - a);
}
