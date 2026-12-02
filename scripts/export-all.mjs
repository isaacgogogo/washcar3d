import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { generateAllVehicles } from '../src/vehicles.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');
const modelsRoot = path.join(rootDir, 'models');
fs.mkdirSync(modelsRoot, { recursive: true });

function eulerXYZToQuat([rx, ry, rz]) {
  const cx = Math.cos(rx * 0.5), sx = Math.sin(rx * 0.5);
  const cy = Math.cos(ry * 0.5), sy = Math.sin(ry * 0.5);
  const cz = Math.cos(rz * 0.5), sz = Math.sin(rz * 0.5);
  return [
    sx * cy * cz + cx * sy * sz,
    cx * sy * cz - sx * cy * sz,
    cx * cy * sz + sx * sy * cz,
    cx * cy * cz - sx * sy * sz,
  ];
}

function computeMinMax3(arr) {
  const min = [Infinity, Infinity, Infinity];
  const max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < arr.length; i += 3) {
    for (let k = 0; k < 3; k++) {
      const v = arr[i + k];
      if (v < min[k]) min[k] = v;
      if (v > max[k]) max[k] = v;
    }
  }
  return { min, max };
}

function buildGLB(model) {
  const binChunks = [];
  let byteOffset = 0;

  const appendBuffer = (typedArray) => {
    const raw = Buffer.from(typedArray.buffer, typedArray.byteOffset, typedArray.byteLength);
    const padLen = (4 - (raw.length % 4)) % 4;
    const padded = padLen ? Buffer.concat([raw, Buffer.alloc(padLen)]) : raw;
    const offset = byteOffset;
    binChunks.push(padded);
    byteOffset += padded.length;
    return { offset, byteLength: raw.length };
  };

  const materialKeys = Object.keys(model.materials);
  const materialIndexMap = new Map();
  const gltfMaterials = materialKeys.map((key, idx) => {
    materialIndexMap.set(key, idx);
    const m = model.materials[key];
    const mat = {
      name: m.name,
      pbrMetallicRoughness: {
        baseColorFactor: m.baseColor,
        metallicFactor: m.metallic,
        roughnessFactor: m.roughness,
      },
      doubleSided: false,
    };
    if (m.baseColor[3] < 0.99) mat.alphaMode = 'BLEND';
    if (m.emissive && (m.emissive[0] > 0 || m.emissive[1] > 0 || m.emissive[2] > 0)) {
      mat.emissiveFactor = m.emissive;
    }
    return mat;
  });

  const bufferViews = [];
  const accessors = [];
  const meshes = [];
  const nodes = [];
  const childNodeIndices = [];

  for (const part of model.parts) {
    const posBuf = appendBuffer(part.positions);
    const normBuf = appendBuffer(part.normals);
    const uvBuf = appendBuffer(part.uvs);
    const idxBuf = appendBuffer(part.indices);

    const posView = bufferViews.length;
    bufferViews.push({ buffer: 0, byteOffset: posBuf.offset, byteLength: posBuf.byteLength, target: 34962 });
    const normView = bufferViews.length;
    bufferViews.push({ buffer: 0, byteOffset: normBuf.offset, byteLength: normBuf.byteLength, target: 34962 });
    const uvView = bufferViews.length;
    bufferViews.push({ buffer: 0, byteOffset: uvBuf.offset, byteLength: uvBuf.byteLength, target: 34962 });
    const idxView = bufferViews.length;
    bufferViews.push({ buffer: 0, byteOffset: idxBuf.offset, byteLength: idxBuf.byteLength, target: 34963 });

    const { min, max } = computeMinMax3(part.positions);
    const vCount = part.positions.length / 3;

    const posAcc = accessors.length;
    accessors.push({ bufferView: posView, componentType: 5126, count: vCount, type: 'VEC3', min, max });
    const normAcc = accessors.length;
    accessors.push({ bufferView: normView, componentType: 5126, count: vCount, type: 'VEC3' });
    const uvAcc = accessors.length;
    accessors.push({ bufferView: uvView, componentType: 5126, count: vCount, type: 'VEC2' });
    const idxAcc = accessors.length;
    accessors.push({ bufferView: idxView, componentType: 5125, count: part.indices.length, type: 'SCALAR' });

    const meshIdx = meshes.length;
    meshes.push({
      name: part.name,
      primitives: [{ attributes: { POSITION: posAcc, NORMAL: normAcc, TEXCOORD_0: uvAcc }, indices: idxAcc, material: materialIndexMap.get(part.material) ?? 0 }],
    });

    const nodeIdx = nodes.length;
    const node = { name: part.name, mesh: meshIdx };
    if (part.translation.some((v) => v !== 0)) node.translation = part.translation;
    if (part.rotation.some((v) => v !== 0)) node.rotation = eulerXYZToQuat(part.rotation);
    nodes.push(node);
    childNodeIndices.push(nodeIdx);
  }

  const rootNodeIdx = nodes.length;
  nodes.push({ name: model.id, children: childNodeIndices });

  const binBuffer = Buffer.concat(binChunks);
  const gltfJson = {
    asset: { version: '2.0', generator: 'WashApp 3D Fleet Generator' },
    scene: 0,
    scenes: [{ name: model.name, nodes: [rootNodeIdx] }],
    nodes,
    meshes,
    materials: gltfMaterials,
    accessors,
    bufferViews,
    buffers: [{ byteLength: binBuffer.length }],
  };

  let jsonBytes = Buffer.from(JSON.stringify(gltfJson), 'utf8');
  const jsonPad = (4 - (jsonBytes.length % 4)) % 4;
  if (jsonPad) jsonBytes = Buffer.concat([jsonBytes, Buffer.alloc(jsonPad, 0x20)]);

  const totalLen = 12 + 8 + jsonBytes.length + 8 + binBuffer.length;
  const header = Buffer.alloc(12);
  header.writeUInt32LE(0x46546c67, 0);
  header.writeUInt32LE(2, 4);
  header.writeUInt32LE(totalLen, 8);

  const jsonChunkHeader = Buffer.alloc(8);
  jsonChunkHeader.writeUInt32LE(jsonBytes.length, 0);
  jsonChunkHeader.writeUInt32LE(0x4e4f534a, 4);

  const binChunkHeader = Buffer.alloc(8);
  binChunkHeader.writeUInt32LE(binBuffer.length, 0);
  binChunkHeader.writeUInt32LE(0x004e4942, 4);

  return Buffer.concat([header, jsonChunkHeader, jsonBytes, binChunkHeader, binBuffer]);
}

function buildOBJAndMTL(model, mtlFileName) {
  const mtlLines = [`# ${model.name} Materials`];
  for (const [key, m] of Object.entries(model.materials)) {
    mtlLines.push(`newmtl ${key}`);
    mtlLines.push(`Kd ${m.baseColor[0].toFixed(4)} ${m.baseColor[1].toFixed(4)} ${m.baseColor[2].toFixed(4)}`);
    mtlLines.push(`d ${m.baseColor[3].toFixed(4)}`);
    mtlLines.push(`Ks ${(1 - m.roughness).toFixed(4)} ${(1 - m.roughness).toFixed(4)} ${(1 - m.roughness).toFixed(4)}`);
    if (m.emissive && (m.emissive[0] > 0 || m.emissive[1] > 0 || m.emissive[2] > 0)) {
      mtlLines.push(`Ke ${m.emissive[0].toFixed(4)} ${m.emissive[1].toFixed(4)} ${m.emissive[2].toFixed(4)}`);
    }
    mtlLines.push('');
  }

  const objLines = [`# ${model.name}`, `mtllib ${mtlFileName}`];
  let vOffset = 1;

  for (const part of model.parts) {
    objLines.push(`o ${part.name}`);
    objLines.push(`usemtl ${part.material}`);
    const [tx, ty, tz] = part.translation;
    const [rx, ry, rz] = part.rotation;
    const cx = Math.cos(rx), sx = Math.sin(rx);
    const cy = Math.cos(ry), sy = Math.sin(ry);
    const cz = Math.cos(rz), sz = Math.sin(rz);

    const transformVec = (x, y, z, isNormal = false) => {
      const y1 = y * cx - z * sx, z1 = y * sx + z * cx, x1 = x;
      const x2 = x1 * cy + z1 * sy, z2 = -x1 * sy + z1 * cy, y2 = y1;
      const x3 = x2 * cz - y2 * sz, y3 = x2 * sz + y2 * cz, z3 = z2;
      return isNormal ? [x3, y3, z3] : [x3 + tx, y3 + ty, z3 + tz];
    };

    const vCount = part.positions.length / 3;
    for (let i = 0; i < vCount; i++) {
      const [vx, vy, vz] = transformVec(part.positions[i * 3], part.positions[i * 3 + 1], part.positions[i * 3 + 2]);
      objLines.push(`v ${vx.toFixed(5)} ${vy.toFixed(5)} ${vz.toFixed(5)}`);
    }
    for (let i = 0; i < vCount; i++) {
      objLines.push(`vt ${part.uvs[i * 2].toFixed(5)} ${part.uvs[i * 2 + 1].toFixed(5)}`);
    }
    for (let i = 0; i < vCount; i++) {
      const [nx, ny, nz] = transformVec(part.normals[i * 3], part.normals[i * 3 + 1], part.normals[i * 3 + 2], true);
      objLines.push(`vn ${nx.toFixed(5)} ${ny.toFixed(5)} ${nz.toFixed(5)}`);
    }
    for (let i = 0; i < part.indices.length; i += 3) {
      const a = part.indices[i] + vOffset;
      const b = part.indices[i + 1] + vOffset;
      const c = part.indices[i + 2] + vOffset;
      objLines.push(`f ${a}/${a}/${a} ${b}/${b}/${b} ${c}/${c}/${c}`);
    }
    vOffset += vCount;
  }

  return { obj: objLines.join('\n'), mtl: mtlLines.join('\n') };
}

function validateModel(model) {
  let bad = 0, degen = 0, minY = Infinity, maxY = -Infinity;
  for (const p of model.parts) {
    const [tx, ty, tz] = p.translation;
    for (let i = 0; i < p.positions.length; i += 3) {
      const x = p.positions[i] + tx, y = p.positions[i + 1] + ty, z = p.positions[i + 2] + tz;
      if (!Number.isFinite(x) || !Number.isFinite(y) || !Number.isFinite(z)) bad++;
      if (p.rotation.every((r) => r === 0)) {
        minY = Math.min(minY, y);
        maxY = Math.max(maxY, y);
      }
    }
    for (let i = 0; i < p.normals.length; i += 3) {
      if (Math.abs(Math.hypot(p.normals[i], p.normals[i + 1], p.normals[i + 2]) - 1) > 0.05) bad++;
    }
    for (let i = 0; i < p.indices.length; i += 3) {
      const a = p.indices[i] * 3, b = p.indices[i + 1] * 3, c = p.indices[i + 2] * 3;
      const ax = p.positions[b] - p.positions[a], ay = p.positions[b + 1] - p.positions[a + 1], az = p.positions[b + 2] - p.positions[a + 2];
      const bx = p.positions[c] - p.positions[a], by = p.positions[c + 1] - p.positions[a + 1], bz = p.positions[c + 2] - p.positions[a + 2];
      if (Math.hypot(ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx) < 1e-9) degen++;
    }
  }
  return { bad, degen, minY: Number(minY.toFixed(4)), maxY: Number(maxY.toFixed(4)) };
}

const fleet = generateAllVehicles();
const summary = [];
const usdzJobs = [];

for (const entry of fleet) {
  const { id, model } = entry;
  const dir = path.join(modelsRoot, id);
  fs.mkdirSync(dir, { recursive: true });

  const validation = validateModel(model);
  const glbBuf = buildGLB(model);
  const glbPath = path.join(dir, `${id}.glb`);
  fs.writeFileSync(glbPath, glbBuf);

  const { obj, mtl } = buildOBJAndMTL(model, `${id}.mtl`);
  const objPath = path.join(dir, `${id}.obj`);
  const mtlPath = path.join(dir, `${id}.mtl`);
  fs.writeFileSync(objPath, obj);
  fs.writeFileSync(mtlPath, mtl);

  const usdzPath = path.join(dir, `${id}.usdz`);
  const usdcPath = path.join(dir, `${id}.usdc`);
  usdzJobs.push({ objPath, usdcPath, usdzPath });

  summary.push({
    id,
    name: model.name,
    jpName: model.jpName,
    ...model.stats,
    glbBytes: glbBuf.length,
    ...validation,
  });
}

// Batch convert all 10 OBJ -> USDC + USDZ in a single Swift invocation
const swiftSrc = `
import Foundation
import ModelIO
import SceneKit

let pairs: [(String, String, String)] = [
${usdzJobs.map((j) => `  (${JSON.stringify(j.objPath)}, ${JSON.stringify(j.usdcPath)}, ${JSON.stringify(j.usdzPath)})`).join(',\n')}
]
for (objP, usdcP, usdzP) in pairs {
  let objURL = URL(fileURLWithPath: objP)
  let usdcURL = URL(fileURLWithPath: usdcP)
  let usdzURL = URL(fileURLWithPath: usdzP)
  let asset = MDLAsset(url: objURL)
  try asset.export(to: usdcURL)
  let scene = try SCNScene(url: objURL, options: nil)
  let ok = scene.write(to: usdzURL, options: nil, delegate: nil, progressHandler: nil)
  print("USDZ", usdzURL.lastPathComponent, ok)
}
`;
execFileSync('swift', ['-e', swiftSrc], { stdio: 'inherit' });

console.table(summary);
