/**
 * Vehicles 01 - 05:
 *   01. K-Wash Mini SUV (Kei Crossover)
 *   02. Kuroneko-Style Kei Delivery Van
 *   03. Sakura JDM Sports Coupe
 *   04. Morita Japanese Fire Ladder Engine
 *   05. HiMedic High-Roof Ambulance
 */
import {
  VehicleAssembler,
  createMaterialSet,
  buildWatertightCabin,
  buildWheelAssembly,
  buildWheelArchesAndWells,
  buildAxleZStations,
  archCutoutBottomY,
  addJapaneseLicensePlate,
  addSideMirrors,
  addHeadlightPair,
  lerp,
} from './mesh-core.js';
import { buildSculptedBodyShell, buildCabOverFront } from './body-shells.js';

function attachFourWheels(asm, frontAxleZ, rearAxleZ, wheelOpts) {
  const { trackX, tireR = 0.305 } = wheelOpts;
  const specs = [
    ['FR',  trackX, frontAxleZ, false],
    ['FL', -trackX, frontAxleZ, true],
    ['RR',  trackX, rearAxleZ,  false],
    ['RL', -trackX, rearAxleZ,  true],
  ];
  for (const [suffix, tx, tz, isLeft] of specs) {
    for (const part of buildWheelAssembly(suffix, tx, tireR, tz, isLeft, wheelOpts)) {
      asm.addPart(part);
    }
  }
}

/**
 * 01. Japanese Retro-Modern Kei Crossover SUV
 */
export function buildKeiSuv() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.20, 0.72, 0.67, 1.0], metallic: 0.36, roughness: 0.20 },
    secondary_paint: { baseColor: [0.95, 0.95, 0.92, 1.0], metallic: 0.12, roughness: 0.22 },
  });
  const asm = new VehicleAssembler('01_kei_suv', 'K-Wash Mini SUV', '軽クロスオーバー SUV', mats);

  const frontAxleZ = 1.10, rearAxleZ = -1.14, tireR = 0.305, halfW = 0.775, trackX = 0.715;
  buildSculptedBodyShell(asm, {
    zFront: 1.70, zRear: -1.67, zCowl: 0.74, zTail: -1.58,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.365, halfW, trackX,
    sillY: 0.25, yHoodFront: 0.80, yCowl: 0.985, yBeltRear: 1.02, yTail: 1.01,
    bumperTopY: 0.485,
    grilleRecess: true, grilleWidth: 0.35, grilleYMin: 0.60, grilleYMax: 0.81,
    doorLineZs: [0.71, -0.14], handleZs: [-0.02, -0.70], handleY: 0.895,
  });

  buildWatertightCabin(asm, {
    zCowl: 0.73, yCowl: 0.985, wCowl: 0.735,
    zRoofF: 0.28, zRoofR: -1.32, yRoof: 1.535, wRoof: 0.605,
    zTail: -1.58, yTail: 1.01, wTail: 0.735, wSideBelt: 0.745,
    bPillarZ: -0.14, roofRails: true, roofSpoiler: true,
  });

  // Recessed slatted grille + chrome surround + emblem
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  trim.addBox(0, 0.708, 1.692, 0.345, 0.088, 0.020);
  for (const sy of [0.665, 0.708, 0.750]) trim.addBox(0, sy, 1.714, 0.325, 0.011, 0.012);
  trim.addBox(0, 0.328, 1.734, 0.28, 0.036, 0.014);
  chrome.addBox(0, 0.802, 1.716, 0.36, 0.013, 0.016);
  chrome.addBox(0, 0.616, 1.718, 0.36, 0.013, 0.016);
  chrome.addBox(-0.352, 0.709, 1.708, 0.015, 0.098, 0.018, [0.6, 0.6, 0.7, 0.7], 0, -0.18, 0);
  chrome.addBox( 0.352, 0.709, 1.708, 0.015, 0.098, 0.018, [0.6, 0.6, 0.7, 0.7], 0,  0.18, 0);
  chrome.addCylinder(0, 0.709, 1.730, 0.040, 0.040, 0.014, 20, 'z');

  // Skid plates & rear trim
  chrome.addBox(0, 0.265, 1.712, 0.33, 0.032, 0.038, [0.6, 0.6, 0.7, 0.7], -0.22, 0, 0);
  chrome.addBox(0, 0.270, -1.675, 0.36, 0.032, 0.038, [0.6, 0.6, 0.7, 0.7], 0.22, 0, 0);
  chrome.addBox(0, 0.78, -1.665, 0.32, 0.018, 0.016);
  chrome.addCylinder(0.42, 0.255, -1.665, 0.036, 0.036, 0.10, 18, 'z');

  // Lights & Japanese yellow Kei plates
  addHeadlightPair(asm, 0.495, 0.708, 1.662, { round: true, r: 0.088, rotY: 0.32 });
  for (const sign of [-1, 1]) {
    const ry = sign * 0.32;
    tlAmber.addCylinder(sign * 0.495 + Math.sin(ry) * 0.01, 0.390, 1.694 + Math.cos(ry) * 0.01, 0.036, 0.033, 0.024, 18, 'z', [0.5, 0.5, 0.7, 0.7], true, true, ry);
    tlRed.addChamferBox(sign * 0.59, 0.77, -1.622, 0.056, 0.135, 0.026, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
    tlAmber.addChamferBox(sign * 0.59, 0.665, -1.628, 0.042, 0.030, 0.024, 0.006, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
  }
  tlRed.addBox(0, 1.555, -1.43, 0.14, 0.014, 0.014);

  addJapaneseLicensePlate(asm, 0, 0.415, 1.744, false, true);
  addJapaneseLicensePlate(asm, 0, 0.585, -1.692, true, true);
  addSideMirrors(asm, 0.745, 1.035, 0.54, 'secondary_paint', 1.0);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.20, tireW: 0.185, spokes: 5, twinSpokes: true });

  return asm.finalize();
}

/**
 * 02. Japanese Kuroneko-Style Kei Delivery Van
 */
export function buildKeiDeliveryVan() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.10, 0.46, 0.36, 1.0], metallic: 0.22, roughness: 0.26 },
    secondary_paint: { baseColor: [0.95, 0.93, 0.84, 1.0], metallic: 0.10, roughness: 0.25 },
    accent_paint: { baseColor: [0.94, 0.54, 0.12, 1.0], metallic: 0.16, roughness: 0.28 },
  });
  const asm = new VehicleAssembler('02_kei_van', 'Kei Delivery Van', '宅配軽バン', mats);

  const frontAxleZ = 1.10, rearAxleZ = -1.10, tireR = 0.275, halfW = 0.745, trackX = 0.68;
  buildSculptedBodyShell(asm, {
    zFront: 1.66, zRear: -1.68, zCowl: 1.18, zTail: -1.60,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.33, halfW, trackX,
    sillY: 0.23, yHoodFront: 0.90, yCowl: 1.14, yBeltRear: 1.16, yTail: 1.16,
    bumperTopY: 0.46, hoodCrown: 0.022,
    grilleRecess: true, grilleWidth: 0.36, grilleYMin: 0.56, grilleYMax: 0.80,
    doorLineZs: [0.52, -0.45], handleZs: [0.60, -0.35], handleY: 0.98,
  });

  // High tall microvan box greenhouse
  buildWatertightCabin(asm, {
    zCowl: 1.17, yCowl: 1.14, wCowl: 0.71,
    zRoofF: 0.86, zRoofR: -1.52, yRoof: 1.84, wRoof: 0.65,
    zTail: -1.60, yTail: 1.16, wTail: 0.715, wSideBelt: 0.72,
    pillarMat: 'secondary_paint', roofMat: 'secondary_paint',
    bPillarZ: 0.52, cPillarHalfZ: 0.11, roofCrown: 0.025, roofSpoiler: false,
    interiorFloorY: 0.52, windshieldBow: 0.032,
  });

  const trim = asm.part('TrimMatte', 'trim_matte');
  const accent = asm.part('DeliveryStripe', 'accent_paint');
  const sec = asm.part('UpperVanPanel', 'secondary_paint');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Delivery orange waist stripe + rear door vertical center split & cargo panel relief
  for (const sign of [-1, 1]) {
    accent.addBox(sign * (halfW - 0.008), 0.78, -0.18, 0.016, 0.045, 1.32);
    // Sliding side door rail groove
    trim.addBox(sign * (halfW - 0.006), 1.11, -0.52, 0.014, 0.018, 0.92);
    // Side delivery cargo signage board
    sec.addChamferBox(sign * (halfW - 0.002), 1.48, -0.60, 0.016, 0.24, 0.75, 0.008);
    accent.addChamferBox(sign * (halfW + 0.010), 1.48, -0.60, 0.008, 0.08, 0.55, 0.004);
  }
  // Roof aerodynamic wind deflector on top front
  accent.addChamferBox(0, 1.91, 0.62, 0.56, 0.055, 0.24, 0.02, [0.5, 0.5, 0.7, 0.7], 0.22, 0, 0);

  // Rear twin cargo doors seam & latch
  trim.addBox(0, 0.85, -1.682, 0.010, 0.34, 0.010);
  chrome.addBox(0.05, 0.86, -1.692, 0.028, 0.055, 0.015);
  chrome.addCylinder(0.38, 0.23, -1.66, 0.028, 0.028, 0.09, 14, 'z');

  // Front microvan grille & wide headlights
  trim.addBox(0, 0.68, 1.652, 0.34, 0.095, 0.020);
  for (const sy of [0.635, 0.68, 0.725]) chrome.addBox(0, sy, 1.672, 0.32, 0.010, 0.012);
  trim.addBox(0, 0.31, 1.688, 0.26, 0.034, 0.014);

  addHeadlightPair(asm, 0.48, 0.69, 1.622, { round: false, w: 0.105, h: 0.068, rotY: 0.25 });
  for (const sign of [-1, 1]) {
    tlRed.addChamferBox(sign * 0.57, 0.74, -1.648, 0.052, 0.16, 0.025, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.14, 0);
    tlAmber.addChamferBox(sign * 0.57, 0.59, -1.652, 0.046, 0.036, 0.024, 0.006, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.14, 0);
  }
  tlRed.addBox(0, 1.845, -1.56, 0.16, 0.016, 0.016);

  addJapaneseLicensePlate(asm, 0, 0.38, 1.702, false, true);
  addJapaneseLicensePlate(asm, 0, 0.58, -1.695, true, true);
  addSideMirrors(asm, 0.71, 1.18, 1.02, 'trim_matte', 0.95);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.175, tireW: 0.165, spokes: 6, twinSpokes: false, caliperColor: false });

  return asm.finalize();
}

/**
 * 03. JDM Sports Coupe ("Sakura GT")
 */
export function buildSportsCoupe() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.84, 0.14, 0.18, 1.0], metallic: 0.48, roughness: 0.16 },
    secondary_paint: { baseColor: [0.12, 0.13, 0.15, 1.0], metallic: 0.35, roughness: 0.24 }, // carbon black roof
    rim_alloy: { baseColor: [0.85, 0.72, 0.38, 1.0], metallic: 0.88, roughness: 0.20 }, // bronze/gold JDM rims
  });
  const asm = new VehicleAssembler('03_sports_coupe', 'Sakura GT Coupe', 'JDM スポーツクーペ', mats);

  const frontAxleZ = 1.32, rearAxleZ = -1.28, tireR = 0.325, halfW = 0.885, trackX = 0.825;
  buildSculptedBodyShell(asm, {
    zFront: 2.12, zRear: -2.04, zCowl: 0.68, zTail: -1.42,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.39, halfW, trackX,
    sillY: 0.18, yHoodFront: 0.58, yCowl: 0.84, yBeltRear: 0.88, yTail: 0.90,
    bumperTopY: 0.40, hoodCrown: 0.025,
    flareMat: 'body_paint', flareOut: 0.038,
    grilleRecess: true, grilleWidth: 0.42, grilleYMin: 0.24, grilleYMax: 0.44,
    doorLineZs: [0.64, -0.42], handleZs: [-0.28], handleY: 0.77,
  });

  // Low-slung fastback coupe greenhouse (seamless rear window flowing into trunk deck)
  buildWatertightCabin(asm, {
    zCowl: 0.67, yCowl: 0.84, wCowl: 0.82,
    zRoofF: 0.05, zRoofR: -0.78, yRoof: 1.26, wRoof: 0.65,
    zTail: -1.42, yTail: 0.90, wTail: 0.81, wSideBelt: 0.84,
    bPillarZ: null, cPillarHalfZ: 0.14, roofCrown: 0.026, roofSpoiler: false,
    interiorFloorY: 0.36, windshieldBow: 0.05, rearWiper: false,
  });

  const trim = asm.part('TrimMatte', 'trim_matte');
  const carbon = asm.part('AeroCarbon', 'secondary_paint');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Aggressive carbon front splitter & side skirt lips
  carbon.addChamferBox(0, 0.165, 2.04, 0.78, 0.020, 0.16, 0.01);
  for (const sign of [-1, 1]) {
    carbon.addBox(sign * (halfW + 0.015), 0.175, 0.02, 0.042, 0.022, 0.88);
  }
  // Large lower front intercooler intake + mesh grille
  trim.addBox(0, 0.31, 2.115, 0.46, 0.075, 0.022);
  for (const sy of [0.275, 0.31, 0.345]) trim.addBox(0, sy, 2.132, 0.44, 0.009, 0.01);
  // Sculpted hood power vents
  for (const sx of [-0.26, 0.26]) {
    trim.addChamferBox(sx, 0.735, 1.34, 0.12, 0.012, 0.18, 0.005, [0.5, 0.5, 0.6, 0.6], 0.12, 0, 0);
  }

  // Pedestal GT Rear Wing on twin aerodynamic uprights
  for (const sx of [-0.46, 0.46]) {
    trim.addConnectingBeam([sx, 0.88, -1.78], [sx, 1.07, -1.84], 0.018, 0.065);
  }
  carbon.addChamferBox(0, 1.08, -1.85, 0.78, 0.018, 0.13, 0.008, [0.1, 0.85, 0.45, 0.95], -0.08, 0, 0);
  for (const sign of [-1, 1]) {
    carbon.addChamferBox(sign * 0.785, 1.07, -1.85, 0.012, 0.075, 0.15, 0.005);
  }

  // Rear carbon diffuser fins + Quad Chrome Exhaust Tips
  carbon.addBox(0, 0.22, -2.01, 0.56, 0.055, 0.065);
  for (const fx of [-0.32, -0.16, 0, 0.16, 0.32]) {
    trim.addBox(fx, 0.21, -2.06, 0.012, 0.045, 0.04);
  }
  for (const ex of [-0.48, -0.37, 0.37, 0.48]) {
    chrome.addCylinder(ex, 0.22, -2.04, 0.042, 0.042, 0.11, 18, 'z');
  }

  // Sleek JDM rectangular LED projector headlights & wide rear lightbar
  addHeadlightPair(asm, 0.53, 0.535, 2.045, { round: false, w: 0.14, h: 0.046, rotY: 0.26 });
  for (const sign of [-1, 1]) {
    tlRed.addChamferBox(sign * 0.60, 0.72, -1.995, 0.14, 0.048, 0.024, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
    tlAmber.addChamferBox(sign * 0.68, 0.66, -1.985, 0.06, 0.022, 0.022, 0.005, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.22, 0);
  }
  tlRed.addBox(0, 0.73, -2.03, 0.44, 0.016, 0.014);

  addJapaneseLicensePlate(asm, 0, 0.31, 2.138, false, false);
  addJapaneseLicensePlate(asm, 0, 0.54, -2.045, true, false);
  addSideMirrors(asm, 0.82, 0.89, 0.46, 'secondary_paint', 0.95);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.225, tireW: 0.22, spokes: 7, twinSpokes: false, deepDish: true });

  return asm.finalize();
}

/**
 * 04. Japanese Fire Ladder Engine ("Morita Fire Truck")
 */
export function buildFireTruck() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.86, 0.10, 0.10, 1.0], metallic: 0.32, roughness: 0.20 },
    secondary_paint: { baseColor: [0.95, 0.95, 0.95, 1.0], metallic: 0.12, roughness: 0.22 },
    chrome: { baseColor: [0.84, 0.86, 0.90, 1.0], metallic: 0.92, roughness: 0.16 },
  });
  const asm = new VehicleAssembler('04_fire_truck', 'Japanese Fire Engine', '消防ポンプはしご車', mats);

  const frontAxleZ = 1.72, rearAxleZ = -1.32, tireR = 0.38, halfW = 0.94, trackX = 0.83;
  buildCabOverFront(asm, {
    zFront: 2.58, zBack: 1.16, frontAxleZ, wheelY: tireR, archR: 0.45,
    halfW, trackX, sillY: 0.38, yBelt: 1.24, yRoof: 2.18,
    cabMat: 'body_paint', roofMat: 'body_paint', bumperMat: 'chrome',
    flareMat: 'body_paint', safetySideWindow: true,
  });

  const body = asm.part('EquipmentBody', 'body_paint');
  const sec = asm.part('WhiteStripe', 'secondary_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const metal = asm.part('LadderMetal', 'metal_dark');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Rear Equipment Body (z = 1.12 back to -2.52) with wheel arch cutouts
  const zStations = buildAxleZStations(1.12, -2.52, -99, rearAxleZ, 0.45, [0.4, -0.4, -2.0]);
  for (const sign of [1, -1]) {
    const grid = [];
    for (const z of zStations) {
      const yb = archCutoutBottomY(z, 0.42, -99, rearAxleZ, tireR, 0.45);
      const col = [];
      for (let j = 0; j <= 4; j++) {
        const v = j / 4;
        col.push([sign * halfW, lerp(yb, 2.08, v), z, sign > 0 ? lerp(0.05, 0.45, (1.12 - z) / 3.64) : lerp(0.95, 0.55, (1.12 - z) / 3.64), lerp(0.08, 0.42, v)]);
      }
      grid.push(col);
    }
    body.addSmoothGrid(grid, sign < 0);
  }
  // Top deck, front/rear walls, chassis frame & rear wheel wells
  body.addChamferBox(0, 2.08, -0.70, halfW, 0.04, 1.82, 0.02, [0.1, 0.65, 0.44, 0.94]);
  body.addBox(0, 1.25, 1.09, halfW - 0.02, 0.83, 0.03);
  body.addBox(0, 1.25, -2.49, halfW - 0.02, 0.83, 0.03);
  trim.addBox(0, 0.36, 0.0, 0.56, 0.08, 2.38);
  buildWheelArchesAndWells(asm, { frontAxleZ: null, rearAxleZ, wheelY: tireR, archR: 0.45, halfW, sillY: 0.42, trackX, flareMat: 'trim_matte', flareOut: 0.04 });

  // White safety stripe + 4 corrugated metallic roll-up equipment shutters
  for (const sign of [-1, 1]) {
    sec.addBox(sign * (halfW + 0.006), 0.92, 1.86, 0.012, 0.055, 0.65);
    sec.addBox(sign * (halfW + 0.006), 0.92, -0.70, 0.012, 0.055, 1.78);
    // 2 Shutter compartments per side
    for (const sz of [0.38, -0.52]) {
      trim.addBox(sign * (halfW + 0.002), 1.48, sz, 0.014, 0.42, 0.36);
      for (let r = 0; r < 8; r++) {
        chrome.addBox(sign * (halfW + 0.012), 1.14 + r * 0.095, sz, 0.010, 0.035, 0.33);
      }
      chrome.addBox(sign * (halfW + 0.018), 1.12, sz, 0.012, 0.02, 0.24);
    }
    // Hose coupling nozzles & pump gauge bay
    metal.addBox(sign * (halfW + 0.005), 1.46, -2.02, 0.016, 0.36, 0.30);
    for (const hy of [1.28, 1.54]) {
      chrome.addCylinder(sign * (halfW + 0.035), hy, -1.94, 0.055, 0.055, 0.06, 16, 'x');
      chrome.addCylinder(sign * (halfW + 0.035), hy, -2.10, 0.055, 0.055, 0.06, 16, 'x');
    }
    // Rear vertical grab handrails
    chrome.addCylinder(sign * (halfW - 0.14), 1.38, -2.55, 0.015, 0.015, 0.95, 10, 'y');
  }

  // Rear step bumper & rear shutter
  chrome.addChamferBox(0, 0.46, -2.56, halfW, 0.065, 0.10, 0.015);
  for (let r = 0; r < 6; r++) {
    chrome.addBox(0, 1.10 + r * 0.12, -2.525, 0.42, 0.045, 0.014);
  }

  // Telescopic Roof Turntable Ladder + Hydraulic Pistons + Water Cannon
  metal.addCylinder(0, 2.18, -1.45, 0.56, 0.58, 0.14, 24, 'y');
  chrome.addCylinder(0, 2.28, -1.45, 0.42, 0.42, 0.08, 24, 'y');
  // Angled telescopic ladder assembly extending forward over cab
  const ladAngle = -0.11;
  for (const lx of [-0.30, 0.30]) {
    chrome.addBox(lx, 2.46, -0.05, 0.032, 0.085, 1.95, [0.5, 0.5, 0.7, 0.7], ladAngle, 0, 0);
  }
  for (let k = 0; k < 13; k++) {
    const rz = lerp(-1.82, 1.72, k / 12);
    const ry = 2.46 - (rz + 0.05) * Math.sin(ladAngle);
    chrome.addCylinder(0, ry + 0.02, rz, 0.016, 0.016, 0.58, 10, 'x');
  }
  // Hydraulic lift pistons
  for (const px of [-0.22, 0.22]) {
    metal.addCylinder(px, 2.32, -0.78, 0.042, 0.042, 0.65, 12, 'y');
  }
  // Water monitor cannon nozzle at ladder tip
  tlRed.addCylinder(0, 2.74, 1.82, 0.045, 0.045, 0.34, 14, 'z');
  chrome.addCylinder(0, 2.74, 2.02, 0.032, 0.048, 0.12, 14, 'z');

  // Front chrome grille & emergency red roof lightbar
  chrome.addChamferBox(0, 0.86, 2.59, 0.48, 0.14, 0.025, 0.01);
  for (const sy of [0.80, 0.86, 0.92]) trim.addBox(0, sy, 2.61, 0.44, 0.015, 0.012);
  chrome.addCylinder(0, 0.86, 2.625, 0.055, 0.055, 0.016, 20, 'z');

  // Emergency roof strobe bar + front grille flashers
  chrome.addBox(0, 2.26, 2.22, 0.66, 0.025, 0.12);
  tlRed.addChamferBox(-0.38, 2.33, 2.22, 0.26, 0.052, 0.10, 0.015);
  tlRed.addChamferBox( 0.38, 2.33, 2.22, 0.26, 0.052, 0.10, 0.015);
  sec.addChamferBox(0, 2.33, 2.22, 0.10, 0.050, 0.09, 0.01);

  addHeadlightPair(asm, 0.65, 0.84, 2.578, { round: true, r: 0.095, rotY: 0.10 });
  for (const sign of [-1, 1]) {
    tlRed.addBox(sign * 0.66, 0.66, 2.58, 0.075, 0.035, 0.02);
    tlRed.addChamferBox(sign * 0.72, 0.82, -2.53, 0.068, 0.14, 0.025, 0.008);
    tlAmber.addChamferBox(sign * 0.72, 0.66, -2.53, 0.068, 0.045, 0.025, 0.008);
  }
  addJapaneseLicensePlate(asm, 0, 0.46, 2.665, false, false);
  addJapaneseLicensePlate(asm, 0, 0.68, -2.54, true, false);
  addSideMirrors(asm, halfW, 1.62, 2.48, 'chrome', 1.25);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.23, tireW: 0.24, spokes: 6, twinSpokes: false, deepDish: true, caliperColor: false });

  return asm.finalize();
}

/**
 * 05. Japanese High-Roof Ambulance ("HiMedic")
 */
export function buildAmbulance() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.95, 0.96, 0.97, 1.0], metallic: 0.14, roughness: 0.18 },
    secondary_paint: { baseColor: [0.91, 0.93, 0.95, 1.0], metallic: 0.18, roughness: 0.22 },
    accent_paint: { baseColor: [0.88, 0.10, 0.12, 1.0], metallic: 0.20, roughness: 0.24 },
  });
  const asm = new VehicleAssembler('05_ambulance', 'HiMedic Ambulance', '高規格救急車', mats);

  const frontAxleZ = 1.54, rearAxleZ = -1.36, tireR = 0.33, halfW = 0.88, trackX = 0.80;
  buildSculptedBodyShell(asm, {
    zFront: 2.42, zRear: -2.38, zCowl: 1.50, zTail: -2.26,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.40, halfW, trackX,
    sillY: 0.27, yHoodFront: 0.92, yCowl: 1.22, yBeltRear: 1.24, yTail: 1.24,
    bumperTopY: 0.52, bodyMat: 'body_paint', bumperMat: 'body_paint', flareMat: 'body_paint',
    grilleRecess: true, grilleWidth: 0.44, grilleYMin: 0.56, grilleYMax: 0.86,
    doorLineZs: [0.68, -0.58], handleZs: [0.78, -0.45], handleY: 1.06,
  });

  buildWatertightCabin(asm, {
    zCowl: 1.49, yCowl: 1.22, wCowl: 0.84,
    zRoofF: 0.94, zRoofR: -2.12, yRoof: 2.16, wRoof: 0.76,
    zTail: -2.26, yTail: 1.24, wTail: 0.84, wSideBelt: 0.85,
    bPillarZ: 0.68, cPillarHalfZ: 0.16, roofCrown: 0.04, roofSpoiler: false,
    interiorFloorY: 0.55, windshieldBow: 0.045,
  });

  const accent = asm.part('MedicalStripes', 'accent_paint');
  const sec = asm.part('AeroRoofPod', 'secondary_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Vivid Japanese Red Medical Stripes + Sloped Solid Rear Medical Wall + Red Cross Emblems
  const whiteWall = asm.part('MedicalSideWalls', 'body_paint');
  for (const sign of [-1, 1]) {
    // Sloped solid white rear medical panel matching cabin tumblehome (0.835 at belt -> 0.745 at roof)
    const wallGrid = [];
    for (const wz of [-0.58, -1.35, -2.14]) {
      const col = [];
      for (let j = 0; j <= 2; j++) {
        const v = j / 2;
        const wy = lerp(1.22, 2.16, v);
        const wx = sign * lerp(0.835, 0.745, v);
        col.push([wx, wy, wz, 0.25, 0.4]);
      }
      wallGrid.push(col);
    }
    whiteWall.addSmoothGrid(wallGrid, sign < 0);

    accent.addBox(sign * (halfW + 0.002), 0.88, -0.10, 0.012, 0.065, 1.78);
    // Side Red Cross badge cleanly mounted flush on sloped medical wall
    accent.addBox(sign * 0.798, 1.66, -1.35, 0.014, 0.15, 0.05, [0.5, 0.5, 0.6, 0.6], 0, 0, sign * 0.095);
    accent.addBox(sign * 0.798, 1.66, -1.35, 0.014, 0.05, 0.15, [0.5, 0.5, 0.6, 0.6], 0, 0, sign * 0.095);
    // Sliding door rail
    trim.addBox(sign * (halfW - 0.004), 1.20, -0.55, 0.014, 0.020, 1.15);
  }
  // High-roof aerodynamic front & rear beacon shrouds + red lightbars
  sec.addChamferBox(0, 2.24, 0.55, 0.72, 0.075, 0.42, 0.03, [0.1, 0.75, 0.4, 0.9], -0.18, 0, 0);
  tlRed.addChamferBox(0, 2.26, 0.92, 0.56, 0.055, 0.05, 0.015);
  tlRed.addChamferBox(0, 2.22, -2.14, 0.56, 0.055, 0.05, 0.015);
  for (const sx of [-0.62, 0.62]) {
    tlRed.addChamferBox(sx, 2.22, -0.55, 0.04, 0.04, 0.18, 0.01);
  }

  // Front grille & ambulance rear step + twin medical doors seam
  trim.addBox(0, 0.72, 2.415, 0.42, 0.115, 0.022);
  for (const sy of [0.66, 0.72, 0.78]) chrome.addBox(0, sy, 2.438, 0.40, 0.014, 0.012);
  trim.addBox(0, 0.36, 2.455, 0.36, 0.045, 0.016);
  chrome.addBox(0, 0.72, 2.448, 0.06, 0.06, 0.014);

  trim.addBox(0, 0.88, -2.382, 0.010, 0.38, 0.010);
  chrome.addChamferBox(0, 0.32, -2.43, 0.64, 0.04, 0.08, 0.012);
  chrome.addBox(0.06, 0.92, -2.39, 0.03, 0.06, 0.015);

  addHeadlightPair(asm, 0.62, 0.74, 2.34, { round: false, w: 0.13, h: 0.072, rotY: 0.25 });
  for (const sign of [-1, 1]) {
    tlRed.addBox(sign * 0.22, 0.76, 2.445, 0.06, 0.03, 0.015);
    tlRed.addChamferBox(sign * 0.61, 0.86, -2.31, 0.058, 0.17, 0.026, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
    tlAmber.addChamferBox(sign * 0.61, 0.67, -2.31, 0.052, 0.040, 0.024, 0.006, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
  }
  addJapaneseLicensePlate(asm, 0, 0.44, 2.468, false, false);
  addJapaneseLicensePlate(asm, 0, 0.64, -2.392, true, false);
  addSideMirrors(asm, halfW - 0.03, 1.32, 1.38, 'body_paint', 1.15);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.21, tireW: 0.20, spokes: 6, twinSpokes: false, caliperColor: false });

  return asm.finalize();
}
