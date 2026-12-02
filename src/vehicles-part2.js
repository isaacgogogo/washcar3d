/**
 * Vehicles 06 - 10:
 *   06. Tokyo Patrol Sedan (Patokā Police Car)
 *   07. Eco Municipal Garbage Compactor Truck
 *   08. Japanese Urban City Route Bus
 *   09. Off-Road 4x4 Double-Cab Pickup
 *   10. Classic Vintage Heritage Coupe (クラシック・ビンテージ)
 */
import {
  MeshBuilder,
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
  clamp,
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
 * 06. Tokyo Patrol Sedan ("Patokā" Black & White Police Car)
 */
export function buildPolicePatrol() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.06, 0.07, 0.09, 1.0], metallic: 0.34, roughness: 0.18 }, // Gloss black lower
    secondary_paint: { baseColor: [0.96, 0.97, 0.98, 1.0], metallic: 0.14, roughness: 0.18 }, // Crisp white upper/hood/roof
    accent_paint: { baseColor: [0.92, 0.74, 0.20, 1.0], metallic: 0.85, roughness: 0.24 }, // Gold police crest
  });
  const asm = new VehicleAssembler('06_police_patrol', 'Tokyo Patrol Car', 'パトカー（警視庁風）', mats);

  const frontAxleZ = 1.40, rearAxleZ = -1.36, tireR = 0.315, halfW = 0.865, trackX = 0.805;
  buildSculptedBodyShell(asm, {
    zFront: 2.26, zRear: -2.18, zCowl: 0.86, zTail: -1.46,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.38, halfW, trackX,
    sillY: 0.20, yHoodFront: 0.72, yCowl: 0.94, yBeltRear: 0.94, yTail: 0.96,
    bumperTopY: 0.45, hoodCrown: 0.028,
    bodyMat: 'body_paint', hoodMat: 'secondary_paint', rearUpperMat: 'body_paint', deckMat: 'secondary_paint',
    bumperMat: 'body_paint', flareMat: 'body_paint', flareOut: 0.035,
    grilleRecess: true, grilleWidth: 0.38, grilleYMin: 0.48, grilleYMax: 0.70,
    doorLineZs: [0.80, -0.10, -0.98], handleZs: [0.02, -0.82], handleY: 0.84,
  });

  buildWatertightCabin(asm, {
    zCowl: 0.85, yCowl: 0.94, wCowl: 0.81,
    zRoofF: 0.16, zRoofR: -0.82, yRoof: 1.44, wRoof: 0.67,
    zTail: -1.46, yTail: 0.96, wTail: 0.80, wSideBelt: 0.82,
    pillarMat: 'secondary_paint', roofMat: 'secondary_paint',
    bPillarZ: -0.10, cPillarHalfZ: 0.12, roofCrown: 0.028, roofSpoiler: false,
    interiorFloorY: 0.39, windshieldBow: 0.045, rearWiper: false,
  });

  const white = asm.part('PatrolUpperWhite', 'secondary_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const gold = asm.part('PoliceCrest', 'accent_paint');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');
  const halo = asm.part('PatrolStrobes', 'headlight_halo');

  // Classic Japanese Patokā white upper-door band (flush along doors & front fender)
  for (const sign of [-1, 1]) {
    white.addBox(sign * (halfW - 0.018), 0.835, -0.22, 0.022, 0.11, 1.08);
    white.addBox(sign * (halfW - 0.032), 0.805, 0.98, 0.022, 0.075, 0.18);
  }

  // Elevated V-shaped Tokyo Police Roof Lightbar (iconic raised pedestal!)
  white.addChamferBox(0, 1.50, -0.24, 0.34, 0.055, 0.14, 0.015);
  chrome.addBox(0, 1.56, -0.24, 0.54, 0.014, 0.08);
  tlRed.addChamferBox(-0.34, 1.61, -0.20, 0.24, 0.048, 0.095, 0.015, [0.5, 0.5, 0.7, 0.7], 0, -0.26, 0);
  tlRed.addChamferBox( 0.34, 1.61, -0.20, 0.24, 0.048, 0.095, 0.015, [0.5, 0.5, 0.7, 0.7], 0,  0.26, 0);
  white.addChamferBox(0, 1.61, -0.25, 0.095, 0.046, 0.085, 0.01);

  // Front grille + Gold Tokyo Police Crest + bumper white patrol strobes
  trim.addBox(0, 0.59, 2.245, 0.37, 0.092, 0.020);
  for (const sy of [0.545, 0.59, 0.635]) chrome.addBox(0, sy, 2.265, 0.35, 0.010, 0.012);
  chrome.addBox(0, 0.692, 2.265, 0.38, 0.014, 0.016);
  chrome.addBox(0, 0.495, 2.268, 0.38, 0.014, 0.016);
  gold.addCylinder(0, 0.59, 2.28, 0.048, 0.042, 0.014, 16, 'z');
  trim.addBox(0, 0.28, 2.295, 0.36, 0.04, 0.016);

  // Dual trunk radio whip antennas + twin exhausts
  for (const ax of [-0.54, 0.54]) {
    trim.addCylinder(ax, 1.14, -2.02, 0.008, 0.004, 0.44, 8, 'y');
  }
  for (const ex of [-0.46, 0.46]) chrome.addCylinder(ex, 0.23, -2.18, 0.038, 0.038, 0.10, 16, 'z');

  addHeadlightPair(asm, 0.57, 0.60, 2.18, { round: false, w: 0.135, h: 0.056, rotY: 0.26 });
  for (const sign of [-1, 1]) {
    halo.addBox(sign * 0.44, 0.41, 2.265, 0.05, 0.022, 0.015);
    tlRed.addChamferBox(sign * 0.60, 0.74, -2.14, 0.13, 0.052, 0.024, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.16, 0);
    tlAmber.addChamferBox(sign * 0.68, 0.68, -2.13, 0.055, 0.024, 0.022, 0.005, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.18, 0);
  }
  addJapaneseLicensePlate(asm, 0, 0.34, 2.312, false, false);
  addJapaneseLicensePlate(asm, 0, 0.58, -2.205, true, false);
  addSideMirrors(asm, 0.80, 0.99, 0.66, 'secondary_paint', 1.0);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.205, tireW: 0.195, spokes: 6, twinSpokes: true });

  return asm.finalize();
}

/**
 * 07. Japanese Eco Municipal Garbage Compactor Truck
 */
export function buildGarbageTruck() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.14, 0.66, 0.84, 1.0], metallic: 0.26, roughness: 0.24 }, // Eco sky-blue cab
    secondary_paint: { baseColor: [0.94, 0.96, 0.95, 1.0], metallic: 0.14, roughness: 0.24 }, // White compactor body
    accent_paint: { baseColor: [0.18, 0.74, 0.46, 1.0], metallic: 0.22, roughness: 0.26 }, // Eco green stripe/accents
  });
  const asm = new VehicleAssembler('07_garbage_truck', 'Eco Garbage Truck', '塵芥収集車（パッカー車）', mats);

  const frontAxleZ = 1.64, rearAxleZ = -1.18, tireR = 0.35, halfW = 0.90, trackX = 0.79;
  buildCabOverFront(asm, {
    zFront: 2.44, zBack: 1.12, frontAxleZ, wheelY: tireR, archR: 0.42,
    halfW, trackX, sillY: 0.35, yBelt: 1.18, yRoof: 2.08,
    cabMat: 'body_paint', roofMat: 'secondary_paint', bumperMat: 'trim_matte',
    flareMat: 'trim_matte', safetySideWindow: true,
  });

  const sec = asm.part('CompactorBody', 'secondary_paint');
  const eco = asm.part('EcoGreenAccents', 'accent_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const metal = asm.part('HydraulicsMetal', 'metal_dark');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Main Compactor Body (z = 1.08 back to -1.52) with carved wheel arches
  const zStations = buildAxleZStations(1.08, -1.52, -99, rearAxleZ, 0.42, [0.4, -0.3]);
  for (const sign of [1, -1]) {
    const grid = [];
    for (const z of zStations) {
      const yb = archCutoutBottomY(z, 0.46, -99, rearAxleZ, tireR, 0.42);
      const col = [];
      for (let j = 0; j <= 4; j++) {
        const v = j / 4;
        col.push([sign * (halfW + 0.01), lerp(yb, 2.06, v), z, sign > 0 ? lerp(0.06, 0.44, (1.08 - z) / 2.6) : lerp(0.94, 0.56, (1.08 - z) / 2.6), lerp(0.10, 0.42, v)]);
      }
      grid.push(col);
    }
    sec.addSmoothGrid(grid, sign < 0);
  }
  sec.addChamferBox(0, 2.06, -0.22, halfW + 0.01, 0.04, 1.30, 0.02);
  sec.addBox(0, 1.26, 1.05, halfW - 0.01, 0.80, 0.03);
  sec.addBox(0, 1.26, -1.49, halfW - 0.01, 0.80, 0.03);
  trim.addBox(0, 0.36, -0.05, 0.54, 0.07, 2.15);
  buildWheelArchesAndWells(asm, { frontAxleZ: null, rearAxleZ, wheelY: tireR, archR: 0.42, halfW: halfW + 0.01, sillY: 0.46, trackX, flareMat: 'trim_matte', flareOut: 0.04 });

  // Vertical side stiffening ribs + Eco green chevron stripe + side safety rails
  for (const sign of [-1, 1]) {
    eco.addBox(sign * (halfW + 0.018), 1.48, -0.22, 0.012, 0.14, 1.22);
    for (const rz of [0.85, 0.25, -0.35, -0.95]) {
      sec.addChamferBox(sign * (halfW + 0.022), 1.36, rz, 0.018, 0.62, 0.045, 0.008);
    }
    // Side underrun safety guard bar (yellow/amber & metal)
    tlAmber.addBox(sign * (halfW - 0.04), 0.48, 0.22, 0.024, 0.035, 0.72);
    metal.addBox(sign * (halfW - 0.04), 0.36, 0.22, 0.022, 0.030, 0.72);
  }

  // Sculpted Rear Compactor Tailgate & Angled Loading Hopper (-1.52 to -2.42)
  eco.addChamferBox(0, 1.46, -1.94, halfW, 0.56, 0.44, 0.04, [0.5, 0.75, 0.9, 0.94], 0.18, 0, 0);
  // Dark recessed rear hopper trough & hydraulic packer scoop
  trim.addBox(0, 0.82, -2.02, halfW - 0.10, 0.24, 0.36, [0.5, 0.75, 0.9, 0.94], -0.24, 0, 0);
  metal.addBox(0, 1.06, -2.26, halfW - 0.12, 0.12, 0.10, [0.5, 0.75, 0.9, 0.94], 0.25, 0, 0);
  // Twin side hydraulic lift rams (chrome pistons inside dark cylinders)
  for (const sign of [-1, 1]) {
    metal.addCylinder(sign * (halfW + 0.04), 1.56, -1.60, 0.045, 0.045, 0.78, 12, 'y', [0.5, 0.5, 0.6, 0.6]);
    chrome.addCylinder(sign * (halfW + 0.04), 1.12, -1.60, 0.026, 0.026, 0.38, 12, 'y');
    chrome.addCylinder(sign * (halfW - 0.06), 1.15, -2.42, 0.014, 0.014, 0.75, 10, 'y');
  }
  // Rear step bumper & amber roof safety beacons
  metal.addChamferBox(0, 0.46, -2.28, halfW - 0.04, 0.055, 0.14, 0.015);
  tlAmber.addCylinder(-0.56, 2.18, 2.08, 0.075, 0.065, 0.11, 18, 'y');
  tlAmber.addCylinder( 0.56, 2.18, 2.08, 0.075, 0.065, 0.11, 18, 'y');

  // Front grille & lights
  trim.addBox(0, 0.82, 2.44, 0.48, 0.12, 0.022);
  for (const sy of [0.76, 0.82, 0.88]) chrome.addBox(0, sy, 2.462, 0.45, 0.012, 0.012);
  addHeadlightPair(asm, 0.64, 0.80, 2.38, { round: false, w: 0.12, h: 0.068, rotY: 0.18 });
  for (const sign of [-1, 1]) {
    tlRed.addChamferBox(sign * 0.68, 0.64, -2.35, 0.08, 0.05, 0.025, 0.008);
    tlAmber.addChamferBox(sign * 0.54, 0.64, -2.35, 0.055, 0.05, 0.025, 0.008);
  }

  addJapaneseLicensePlate(asm, 0, 0.44, 2.52, false, false);
  addJapaneseLicensePlate(asm, 0, 0.58, -2.36, true, false);
  addSideMirrors(asm, halfW, 1.56, 2.34, 'trim_matte', 1.2);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.215, tireW: 0.22, spokes: 6, twinSpokes: false, deepDish: true, caliperColor: false });

  return asm.finalize();
}

/**
 * 08. Japanese Low-Floor Urban City Route Bus
 */
export function buildCityBus() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.12, 0.54, 0.38, 1.0], metallic: 0.24, roughness: 0.24 }, // Transit emerald lower
    secondary_paint: { baseColor: [0.96, 0.94, 0.87, 1.0], metallic: 0.10, roughness: 0.24 }, // Warm transit cream upper
    accent_paint: { baseColor: [0.94, 0.48, 0.14, 1.0], metallic: 0.18, roughness: 0.26 }, // Orange belt accent
  });
  const asm = new VehicleAssembler('08_city_bus', 'Japanese Route Bus', '都市路線バス', mats);

  const frontAxleZ = 1.98, rearAxleZ = -1.78, tireR = 0.40, archR = 0.47, halfW = 1.02, trackX = 0.90;
  const zFront = 3.04, zRear = -3.04, sillY = 0.30, yBelt = 1.18, yWinTop = 2.08, yRoof = 2.46;

  const lower = asm.part('BusLowerBody', 'body_paint');
  const upper = asm.part('BusUpperCream', 'secondary_paint');
  const accent = asm.part('BusAccentBand', 'accent_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const glass = asm.part('WindowsGlass', 'glass');
  const interior = asm.part('BusInterior', 'interior_dark');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const led = asm.part('DestinationLED', 'taillight_amber');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');

  // 1. Lower Bus Sides (with front + rear wheel arch cutouts)
  const zStations = buildAxleZStations(zFront - 0.10, zRear + 0.10, frontAxleZ, rearAxleZ, archR, [1.2, 0.2, -0.8]);
  for (const sign of [1, -1]) {
    const grid = [];
    for (const z of zStations) {
      const yb = archCutoutBottomY(z, sillY, frontAxleZ, rearAxleZ, tireR, archR);
      const col = [];
      for (let j = 0; j <= 4; j++) {
        const v = j / 4;
        col.push([sign * halfW, lerp(yb, yBelt, v), z, sign > 0 ? lerp(0.03, 0.47, (zFront - z) / 5.88) : lerp(0.97, 0.53, (zFront - z) / 5.88), lerp(0.06, 0.42, v)]);
      }
      grid.push(col);
    }
    lower.addSmoothGrid(grid, sign < 0);
  }

  // Front & Rear lower bus panels + wrap-around bumpers
  lower.addChamferBox(0, (sillY + yBelt) * 0.5, zFront - 0.08, halfW - 0.02, (yBelt - sillY) * 0.5, 0.08, 0.03);
  lower.addChamferBox(0, (sillY + yBelt) * 0.5, zRear + 0.08, halfW - 0.02, (yBelt - sillY) * 0.5, 0.08, 0.03);
  trim.addChamferBox(0, sillY + 0.09, zFront - 0.02, halfW + 0.015, 0.10, 0.08, 0.02);
  trim.addChamferBox(0, sillY + 0.09, zRear + 0.02, halfW + 0.015, 0.10, 0.08, 0.02);
  trim.addBox(0, sillY + 0.02, 0, 0.68, 0.04, 2.86);
  buildWheelArchesAndWells(asm, { frontAxleZ, rearAxleZ, wheelY: tireR, archR, halfW, sillY, trackX, flareMat: 'trim_matte', flareOut: 0.035 });

  // Orange transit beltline stripe
  for (const sign of [-1, 1]) {
    accent.addBox(sign * (halfW + 0.008), yBelt - 0.06, 0, 0.012, 0.055, 2.94);
  }
  accent.addBox(0, yBelt - 0.06, zFront + 0.004, halfW - 0.02, 0.055, 0.012);
  accent.addBox(0, yBelt - 0.06, zRear - 0.004, halfW - 0.02, 0.055, 0.012);

  // 2. Bus Dark Interior Floor, Driver Station & Passenger Seat Rows
  interior.addBox(0, 0.48, 0, halfW - 0.14, 0.04, 2.85);
  interior.addChamferBox(0.32, 1.04, zFront - 0.25, 0.55, 0.16, 0.18, 0.02);
  interior.addCylinder(0.42, 1.24, zFront - 0.42, 0.18, 0.18, 0.025, 18, 'y');
  for (let r = 0; r < 6; r++) {
    const sz = 1.4 - r * 0.78;
    for (const sx of [-0.52, 0.52]) {
      interior.addBox(sx, 0.74, sz, 0.22, 0.12, 0.18);
      interior.addBox(sx, 1.02, sz - 0.14, 0.21, 0.24, 0.06);
    }
  }

  // 3. Watertight Window Frame, Pillars, Rubber Seals, Destination Header & Roof
  for (const sign of [-1, 1]) {
    // Front & rear corner pillars
    upper.addBox(sign * (halfW - 0.045), (yBelt + yRoof) * 0.5, zFront - 0.08, 0.055, (yRoof - yBelt) * 0.5, 0.085);
    upper.addBox(sign * (halfW - 0.045), (yBelt + yRoof) * 0.5, zRear + 0.08, 0.055, (yRoof - yBelt) * 0.5, 0.085);
    // Side window mullions
    for (const mz of [1.85, 0.95, 0.05, -0.85, -1.75]) {
      trim.addBox(sign * (halfW - 0.025), (yBelt + yWinTop) * 0.5, mz, 0.028, (yWinTop - yBelt) * 0.5 + 0.02, 0.032);
    }
    // Side window bottom & top rubber gaskets
    trim.addBox(sign * (halfW - 0.015), yBelt + 0.01, 0, 0.022, 0.022, 2.90);
    trim.addBox(sign * (halfW - 0.015), yWinTop - 0.01, 0, 0.022, 0.022, 2.90);
  }
  // Upper cream header band above windows + curved transit roof + 3 roof AC pods
  upper.addChamferBox(0, (yWinTop + yRoof) * 0.5, 0, halfW - 0.01, (yRoof - yWinTop) * 0.5, 2.96, 0.04);
  upper.addChamferBox(0, yRoof + 0.03, 0, halfW - 0.06, 0.045, 2.86, 0.03);
  for (const az of [1.35, -0.15, -1.65]) {
    upper.addChamferBox(0, yRoof + 0.13, az, 0.66, 0.08, 0.52, 0.03);
    trim.addBox(0, yRoof + 0.14, az, 0.52, 0.05, 0.36);
  }

  // Front & Rear Window Rubber Gaskets + Watertight Glass Panels
  trim.addBox(0, yBelt + 0.01, zFront - 0.04, halfW - 0.05, 0.024, 0.04);
  trim.addBox(0, yWinTop - 0.01, zFront - 0.04, halfW - 0.05, 0.024, 0.04);
  trim.addBox(0, (yBelt + yWinTop) * 0.5, zFront - 0.01, 0.02, (yWinTop - yBelt) * 0.5, 0.02); // split windshield center mullion
  trim.addBox(0, 1.42, zRear + 0.04, halfW - 0.08, 0.024, 0.04); // rear window bottom gasket
  trim.addBox(0, yWinTop - 0.01, zRear + 0.04, halfW - 0.08, 0.024, 0.04);

  // Glass (seated deeply inside frames on all 4 sides)
  glass.addBox(0, (yBelt + yWinTop) * 0.5, zFront - 0.03, halfW - 0.04, (yWinTop - yBelt) * 0.5 + 0.02, 0.016);
  glass.addBox(0, (1.42 + yWinTop) * 0.5, zRear + 0.03, halfW - 0.06, (yWinTop - 1.42) * 0.5 + 0.02, 0.016);
  for (const sign of [-1, 1]) {
    glass.addBox(sign * (halfW - 0.032), (yBelt + yWinTop) * 0.5, 0, 0.014, (yWinTop - yBelt) * 0.5 + 0.02, 2.94);
  }

  // Left-side (-X Japanese curb side!) Front & Center Folding Passenger Doors
  for (const dz of [2.42, 0.05]) {
    trim.addBox(-halfW - 0.004, 1.24, dz, 0.018, 0.86, 0.44);
    glass.addBox(-halfW - 0.012, 1.38, dz - 0.16, 0.014, 0.54, 0.16);
    glass.addBox(-halfW - 0.012, 1.38, dz + 0.16, 0.014, 0.54, 0.16);
    trim.addBox(-halfW - 0.015, 1.24, dz, 0.014, 0.82, 0.018); // center fold gasket
  }

  // Front & Side Glowing Amber LED Destination Boards
  trim.addBox(0, 2.24, zFront - 0.01, 0.62, 0.11, 0.025);
  led.addBox(0, 2.24, zFront + 0.008, 0.56, 0.075, 0.012);
  trim.addBox(-halfW - 0.005, 1.94, 0.72, 0.02, 0.09, 0.36);
  led.addBox(-halfW - 0.015, 1.94, 0.72, 0.01, 0.06, 0.32);

  // Heavy Bus Wipers, Headlights, Taillights, Plates & Mirrors
  trim.addBox(-0.42, yBelt + 0.04, zFront + 0.01, 0.34, 0.016, 0.016);
  trim.addBox( 0.42, yBelt + 0.04, zFront + 0.01, 0.34, 0.016, 0.016);
  addHeadlightPair(asm, 0.72, 0.70, zFront - 0.01, { round: false, w: 0.135, h: 0.068, rotY: 0.06 });
  for (const sign of [-1, 1]) {
    tlRed.addChamferBox(sign * 0.78, 0.78, zRear - 0.005, 0.08, 0.16, 0.022, 0.008);
    led.addChamferBox(sign * 0.78, 0.62, zRear - 0.005, 0.08, 0.045, 0.022, 0.006);
  }
  addJapaneseLicensePlate(asm, 0, 0.42, zFront + 0.068, false, false);
  addJapaneseLicensePlate(asm, 0, 0.58, zRear - 0.065, true, false);
  addSideMirrors(asm, halfW, 1.92, zFront + 0.08, 'trim_matte', 1.35);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.24, tireW: 0.25, spokes: 6, twinSpokes: false, deepDish: true, caliperColor: false });

  return asm.finalize();
}

/**
 * 09. Japanese Off-Road 4x4 Double-Cab Pickup ("Hilux 4x4")
 */
export function buildPickup4x4() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.18, 0.38, 0.56, 1.0], metallic: 0.40, roughness: 0.22 }, // Rugged metallic steel blue
    secondary_paint: { baseColor: [0.18, 0.38, 0.56, 1.0], metallic: 0.40, roughness: 0.22 },
    accent_paint: { baseColor: [0.92, 0.52, 0.12, 1.0], metallic: 0.25, roughness: 0.28 },
  });
  const asm = new VehicleAssembler('09_pickup_4x4', '4x4 Off-Road Pickup', 'オフロード 4WD ピックアップ', mats);

  const frontAxleZ = 1.46, rearAxleZ = -1.36, tireR = 0.375, halfW = 0.89, trackX = 0.83;
  buildSculptedBodyShell(asm, {
    zFront: 2.38, zRear: -2.36, zCowl: 1.02, zTail: -0.78,
    frontAxleZ, rearAxleZ, wheelY: tireR, archR: 0.445, halfW, trackX,
    sillY: 0.35, yHoodFront: 1.00, yCowl: 1.18, yBeltRear: 1.18, yTail: 1.18,
    bumperTopY: 0.62, hoodCrown: 0.036, flareOut: 0.062,
    grilleRecess: true, grilleWidth: 0.44, grilleYMin: 0.68, grilleYMax: 0.96,
    trunkOpenBed: true,
    doorLineZs: [0.92, 0.12, -0.66], handleZs: [0.24, -0.52], handleY: 1.04,
  });

  // Double-cab watertight cabin (ending cleanly at zTail = -0.78 before the open cargo bed!)
  buildWatertightCabin(asm, {
    zCowl: 1.01, yCowl: 1.18, wCowl: 0.84,
    zRoofF: 0.46, zRoofR: -0.64, yRoof: 1.78, wRoof: 0.72,
    zTail: -0.78, yTail: 1.18, wTail: 0.84, wSideBelt: 0.85,
    pillarMat: 'body_paint', roofMat: 'body_paint',
    bPillarZ: 0.12, cPillarHalfZ: 0.10, roofCrown: 0.028, roofSpoiler: false,
    interiorFloorY: 0.56, windshieldBow: 0.04, rearWiper: false,
  });

  const trim = asm.part('TrimMatte', 'trim_matte');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const metal = asm.part('OffRoadSteel', 'metal_dark');
  const halo = asm.part('OffRoadLED', 'headlight_halo');
  const lens = asm.part('OffRoadLenses', 'headlight_lens');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');
  const tlAmber = asm.part('TaillightsAmber', 'taillight_amber');

  // Muscular Front Grille + Steel Bullbar + Twin Off-Road Spotlights
  trim.addBox(0, 0.82, 2.365, 0.42, 0.12, 0.022);
  for (const sy of [0.76, 0.82, 0.88]) chrome.addBox(0, sy, 2.388, 0.40, 0.014, 0.012);
  chrome.addBox(0, 0.95, 2.388, 0.43, 0.016, 0.016);
  // Steel front bullbar + skid plate
  metal.addBox(0, 0.56, 2.48, 0.52, 0.025, 0.025);
  metal.addBox(0, 0.76, 2.48, 0.44, 0.022, 0.022);
  for (const bx of [-0.36, 0.36]) {
    metal.addBox(bx, 0.62, 2.45, 0.026, 0.16, 0.055);
    // Auxiliary round rally spotlights
    metal.addCylinder(bx * 0.58, 0.66, 2.49, 0.068, 0.068, 0.036, 20, 'z');
    lens.addCylinder(bx * 0.58, 0.66, 2.51, 0.056, 0.056, 0.012, 20, 'z');
  }
  chrome.addBox(0, 0.38, 2.40, 0.38, 0.04, 0.06, [0.5, 0.5, 0.6, 0.6], -0.26, 0, 0);

  // Side step nerf bars between wheel arches
  for (const sign of [-1, 1]) {
    metal.addBox(sign * (halfW + 0.065), 0.34, 0.08, 0.055, 0.020, 0.86);
    metal.addBox(sign * (halfW + 0.02), 0.35, 0.65, 0.04, 0.016, 0.025);
    metal.addBox(sign * (halfW + 0.02), 0.35, -0.45, 0.04, 0.016, 0.025);
  }

  // Tubular Sport Roll Bar + Roof LED Off-Road Lightbar
  for (const sign of [-1, 1]) {
    metal.addCylinder(sign * 0.66, 1.48, -0.92, 0.032, 0.032, 0.62, 12, 'y');
    metal.addConnectingBeam([sign * 0.66, 1.76, -0.92], [sign * 0.66, 1.20, -1.52], 0.028, 0.028);
  }
  metal.addCylinder(0, 1.78, -0.92, 0.032, 0.032, 1.34, 12, 'x');
  // Roof LED off-road bar above windshield
  trim.addBox(0, 1.84, 0.44, 0.54, 0.032, 0.04);
  halo.addBox(0, 1.84, 0.482, 0.50, 0.020, 0.010);

  // Full-size Spare Tire mounted in open cargo bed!
  for (const spPart of buildWheelAssembly('SpareBed', 0, 1.12, -1.52, false, { tireR: 0.34, rimR: 0.20, tireW: 0.21, spokes: 6, twinSpokes: false, treadGrooves: true, caliperColor: false })) {
    // Rotate spare wheel flat into cargo bed by modifying rotation to lay on Y
    spPart.rotation = [0, 0, Math.PI * 0.5];
    spPart.translation = [0, 0.95, -1.54];
    asm.addPart(spPart);
  }

  addHeadlightPair(asm, 0.60, 0.84, 2.31, { round: false, w: 0.135, h: 0.068, rotY: 0.26 });
  for (const sign of [-1, 1]) {
    tlRed.addChamferBox(sign * 0.72, 0.92, -2.315, 0.054, 0.145, 0.026, 0.008, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.22, 0);
    tlAmber.addChamferBox(sign * 0.72, 0.77, -2.315, 0.046, 0.036, 0.024, 0.006, [0.8, 0.8, 0.9, 0.9], 0, sign * -0.22, 0);
  }
  chrome.addBox(0, 1.06, -2.37, 0.12, 0.022, 0.015); // tailgate latch
  addJapaneseLicensePlate(asm, 0, 0.50, 2.455, false, false);
  addJapaneseLicensePlate(asm, 0, 0.52, -2.385, true, false);
  addSideMirrors(asm, halfW - 0.02, 1.24, 0.92, 'chrome', 1.15);
  attachFourWheels(asm, frontAxleZ, rearAxleZ, { trackX, tireR, rimR: 0.21, tireW: 0.23, spokes: 6, twinSpokes: false, deepDish: true, treadGrooves: true });

  return asm.finalize();
}

/**
 * 10. Classic Vintage Heritage Coupe ("クラシック・ビンテージ")
 */
export function buildVintageClassicCar() {
  const mats = createMaterialSet({
    body_paint: { baseColor: [0.46, 0.07, 0.11, 1.0], metallic: 0.38, roughness: 0.16 }, // Deep Royal Claret Burgundy
    secondary_paint: { baseColor: [0.95, 0.90, 0.78, 1.0], metallic: 0.12, roughness: 0.20 }, // Warm Cream / Ivory (Fenders, Roof, Whitewalls)
    accent_paint: { baseColor: [0.88, 0.70, 0.32, 1.0], metallic: 0.86, roughness: 0.22 }, // Champagne Brass/Gold Emblem & Trim
  });
  const asm = new VehicleAssembler('10_vintage_car', 'Classic Vintage Coupe', 'クラシック・ビンテージ', mats);

  const body = asm.part('BodyShell', 'body_paint');
  const fenderPaint = asm.part('FendersAndRunningBoards', 'secondary_paint');
  const chrome = asm.part('ChromeAccents', 'chrome');
  const gold = asm.part('GoldEmblems', 'accent_paint');
  const trim = asm.part('TrimMatte', 'trim_matte');
  const interior = asm.part('CabinInterior', 'interior_dark');
  const well = asm.part('WheelWells', 'inner_well');
  const lens = asm.part('HeadlightLenses', 'headlight_lens');
  const halo = asm.part('HeadlightHalos', 'headlight_halo');
  const tlRed = asm.part('TaillightsRed', 'taillight_red');

  const frontAxleZ = 1.44;
  const rearAxleZ = -1.30;
  const tireR = 0.335;
  const rimR = 0.215;
  const tireW = 0.142;
  const trackX = 0.755;

  // 1. Solid Lower Chassis Frame & Undercarriage Tray (zero see-through gaps)
  interior.addChamferBox(0, 0.34, -0.02, 0.44, 0.12, 1.88, 0.02, [0.4, 0.4, 0.6, 0.6]);
  // Front & rear rigid axles + differential pumpkin peeking beneath chassis
  interior.addCylinder(0, tireR, frontAxleZ, 0.032, 0.032, trackX * 1.92, 12, 'x');
  interior.addCylinder(0, tireR, rearAxleZ, 0.036, 0.036, trackX * 1.92, 12, 'x');
  interior.addCylinder(0, tireR, rearAxleZ, 0.088, 0.088, 0.14, 14, 'x');

  // 2. Central Sculpted Two-Section Fuselage:
  //    (a) Narrow tapered vintage hood & radiator cowl (z = +1.78 -> +0.74)
  //    (b) Coachbuilt coupe doors & sweeping boat-tail trunk deck (z = +0.74 -> -1.86)
  const hullStations = [
    // [z,    halfW, yBot, yBelt, crownY, yUnderTrim]
    [ 1.79, 0.39, 0.38, 0.96, 0.045, 0.34],
    [ 1.62, 0.42, 0.34, 0.99, 0.052, 0.30],
    [ 1.24, 0.48, 0.30, 1.02, 0.058, 0.26],
    [ 0.74, 0.56, 0.28, 1.04, 0.055, 0.25],
    [ 0.20, 0.59, 0.27, 1.04, 0.010, 0.25],
    [-0.56, 0.59, 0.27, 1.04, 0.010, 0.25],
    [-1.24, 0.58, 0.29, 1.04, 0.022, 0.26],
    [-1.56, 0.53, 0.32, 0.89, 0.036, 0.28],
    [-1.80, 0.46, 0.36, 0.68, 0.032, 0.32],
    [-1.88, 0.39, 0.39, 0.54, 0.024, 0.35],
  ];

  // Top hood & rear deck + lower belly wrap for Z stations
  const topGrid = [];
  for (let i = 0; i < hullStations.length; i++) {
    const [z, hw, , yb, cr] = hullStations[i];
    const col = [];
    for (let j = 0; j <= 10; j++) {
      const t = j / 10;
      const xn = (t - 0.5) * 2;
      const x = xn * (hw - 0.015);
      // Slight subtle flat inside cabin area, crowned on hood & trunk
      const inCab = (z < 0.70 && z > -1.20);
      const y = (inCab ? yb - 0.04 : yb) + (1 - xn * xn) * cr - Math.pow(Math.abs(xn), 5) * 0.018;
      const u = lerp(0.55, 0.92, t);
      const v = lerp(0.52, 0.94, i / (hullStations.length - 1));
      col.push([x, y, z, u, v]);
    }
    topGrid.push(col);
  }
  body.addSmoothGrid(topGrid, true);

  // Left & Right Sculpted Side Skins with convex tumblehome waist
  for (const sign of [-1, 1]) {
    const sGrid = [];
    for (let i = 0; i < hullStations.length; i++) {
      const [z, hw, yBot, yBelt] = hullStations[i];
      const col = [];
      for (let k = 0; k <= 5; k++) {
        const s = k / 5;
        const y = lerp(yBot, yBelt, s);
        const bulge = Math.sin(s * Math.PI) * 0.038 - (1 - s) * 0.025;
        const x = sign * (hw + bulge - (s === 5 ? 0.015 : 0));
        const u = sign > 0 ? lerp(0.08, 0.45, i / (hullStations.length - 1)) : lerp(0.92, 0.55, i / (hullStations.length - 1));
        const v = lerp(0.08, 0.32, s);
        col.push([x, y, z, u, v]);
      }
      sGrid.push(col);
    }
    body.addSmoothGrid(sGrid, sign < 0);
  }

  // Front radiator shell nose cap & solid curved rear tail transom
  body.addChamferBox(0, 0.67, 1.77, 0.37, 0.29, 0.045, 0.03, [0.55, 0.52, 0.92, 0.72]);
  body.addChamferBox(0, 0.46, -1.84, 0.39, 0.14, 0.055, 0.03, [0.55, 0.72, 0.92, 0.94]);

  // Classic Chrome Side Waistline Belt Molding (tapered along hood + doors) & Engine Louvers
  for (const sign of [-1, 1]) {
    // Hood side chrome spear (tapered along z = 1.75 -> 0.74)
    chrome.addConnectingBeam([sign * 0.425, 0.96, 1.74], [sign * 0.585, 1.00, 0.74], 0.010, 0.012);
    // Door & rear quarter chrome waist strip (ends neatly at z = -1.32 before curved boat-tail trunk)
    chrome.addBox(sign * 0.605, 1.00, -0.29, 0.016, 0.014, 1.03);

    // 8 classic engine hood louvre slats along each side of the long hood
    for (let l = 0; l < 8; l++) {
      const u = l / 7;
      const lz = lerp(1.60, 0.88, u);
      const lx = lerp(0.455, 0.565, u);
      chrome.addBox(sign * lx, 0.76, lz, 0.013, 0.095, 0.014, [0.4, 0.4, 0.6, 0.6], 0, sign * -0.14, 0);
    }
    // Flush coachbuilt suicide-door vertical seams & teardrop chrome handles
    for (const dz of [0.68, -0.34]) {
      trim.addBox(sign * 0.614, 0.66, dz, 0.008, 0.35, 0.007);
    }
    chrome.addChamferBox(sign * 0.625, 0.89, 0.48, 0.014, 0.014, 0.055, 0.005);
  }
  // Center hood chrome hinge spine
  chrome.addBox(0, 1.052, 1.26, 0.016, 0.014, 0.51);

  // 3. Sweeping Cream Teardrop Fenders + Chrome-Trimmed Running Boards (left & right)
  const addPontoonFender = (sign, profilePts) => {
    const xOuter = 0.885;
    const xLip = 0.895;
    const grid = [];
    for (let i = 0; i < profilePts.length; i++) {
      const [z, yTop, yLipBot, xInner = 0.50] = profilePts[i];
      const t = i / (profilePts.length - 1);
      const u = sign > 0 ? lerp(0.10, 0.44, t) : lerp(0.90, 0.56, t);
      // Cross-section from inner bottom -> inner top -> outer crown -> outer skirt lip -> outer underside tuck
      grid.push([
        [sign * xInner, yLipBot + 0.02, z, u, 0.10],
        [sign * xInner, yTop,           z, u, 0.16],
        [sign * lerp(xInner, xOuter, 0.55), yTop + 0.032, z, u, 0.22],
        [sign * xOuter, yTop - 0.018,   z, u, 0.27],
        [sign * xLip,   yLipBot,        z, u, 0.31],
        [sign * (xOuter - 0.035), yLipBot, z, u, 0.35],
      ]);
    }
    fenderPaint.addSmoothGrid(grid, sign > 0);
  };

  for (const sign of [-1, 1]) {
    // Front Teardrop Fender: gracefully wraps nose apron (1.88), arches high over front axle (1.44), swoops to running board (0.72)
    const frontPts = [];
    for (let i = 0; i <= 18; i++) {
      const z = lerp(1.88, 0.72, i / 18);
      let yTop = 0.315;
      if (z >= 1.44) {
        const u = clamp((1.88 - z) / (1.88 - 1.44), 0, 1);
        yTop = lerp(0.42, 0.785, Math.sin(u * Math.PI * 0.5));
      } else {
        const u = clamp((1.44 - z) / (1.44 - 0.72), 0, 1);
        const sCurve = 0.5 + 0.5 * Math.cos(u * Math.PI);
        yTop = lerp(0.295, 0.785, sCurve);
      }
      const archBot = archCutoutBottomY(z, 0.27, frontAxleZ, -99, tireR, 0.398, 1.92, -99);
      const yLipBot = Math.min(yTop - 0.035, Math.max(0.255, archBot));
      const xIn = lerp(0.35, 0.51, clamp((1.88 - z) / (1.88 - 0.72), 0, 1));
      frontPts.push([z, yTop, yLipBot, xIn]);
    }
    addPontoonFender(sign, frontPts);

    // Front fender cap seal at +1.88 nose & rear edge seal
    fenderPaint.addChamferBox(sign * 0.64, 0.34, 1.85, 0.23, 0.06, 0.04, 0.02);

    // Flat Classic Cream Running Board bridging front & rear fenders + Matte rubber tread ribs
    fenderPaint.addChamferBox(sign * 0.71, 0.265, 0.02, 0.185, 0.032, 0.76, 0.012, [0.1, 0.15, 0.4, 0.35]);
    for (const rx of [0.66, 0.73, 0.80]) {
      trim.addBox(sign * rx, 0.298, 0.02, 0.012, 0.008, 0.64);
    }
    chrome.addBox(sign * 0.892, 0.262, 0.02, 0.010, 0.014, 0.73); // Running board chrome rocker edge

    // Rear Teardrop Fender: rises from running board (-0.64), arches over rear axle (-1.30), drapes down tail (-1.84)
    const rearPts = [];
    for (let i = 0; i <= 18; i++) {
      const z = lerp(-0.64, -1.84, i / 18);
      let yTop = 0.315;
      if (z >= -1.30) {
        const u = clamp((z - -0.64) / (-1.30 - -0.64), 0, 1);
        const sCurve = 0.5 - 0.5 * Math.cos(u * Math.PI);
        yTop = lerp(0.295, 0.785, sCurve);
      } else {
        const u = clamp((-1.30 - z) / (-1.30 - -1.84), 0, 1);
        // Keep genuine circular arch clearance above rear wheel well liner!
        yTop = Math.max(0.415, tireR + 0.45 * Math.cos(u * Math.PI * 0.46));
      }
      const archBot = archCutoutBottomY(z, 0.27, -99, rearAxleZ, tireR, 0.398, 99, -1.88);
      const yLipBot = Math.min(yTop - 0.035, Math.max(0.255, archBot));
      const xIn = lerp(0.51, 0.36, clamp((-0.64 - z) / (-0.64 - -1.84), 0, 1));
      rearPts.push([z, yTop, yLipBot, xIn]);
    }
    addPontoonFender(sign, rearPts);
    fenderPaint.addChamferBox(sign * 0.64, 0.36, -1.81, 0.23, 0.06, 0.04, 0.02);

    // Dark Inner Wheel Well Liners & Backing Discs neatly tucked under fender crowns
    for (const ax of [frontAxleZ, rearAxleZ]) {
      const xTub = sign * 0.48;
      const xOutWell = sign * 0.78;
      const rWell = 0.352;
      const wGrid = [];
      for (let i = 0; i <= 16; i++) {
        const ang = (i / 16) * Math.PI;
        const wz = ax + Math.cos(ang) * rWell;
        const wy = tireR + Math.sin(ang) * rWell;
        wGrid.push([[xTub, wy, wz, 0.5, 0.5], [xOutWell, wy, wz, 0.5, 0.5]]);
      }
      well.addSmoothGrid(wGrid, sign < 0);
      const cIdx = well.addVertex(xTub, tireR, ax, 0.5, 0.5, sign, 0, 0);
      const ring = [];
      for (let i = 0; i <= 16; i++) {
        const ang = (i / 16) * Math.PI;
        ring.push(well.addVertex(xTub, tireR + Math.sin(ang) * rWell, ax + Math.cos(ang) * rWell, 0.5, 0.5, sign, 0, 0));
      }
      for (let i = 0; i < 16; i++) well.addTri(cIdx, sign > 0 ? ring[i + 1] : ring[i], sign > 0 ? ring[i] : ring[i + 1]);
    }
  }

  // 4. Watertight Two-Tone Coupe Cabin + Classic Center Split Windshield Chrome Post
  buildWatertightCabin(asm, {
    zCowl: 0.74, yCowl: 1.04, wCowl: 0.56,
    zRoofF: 0.44, zRoofR: -0.78, yRoof: 1.46, wRoof: 0.52,
    zTail: -1.24, yTail: 1.04, wTail: 0.57,
    wSideBelt: 0.58,
    pillarMat: 'body_paint',
    roofMat: 'secondary_paint',
    bPillarZ: -0.14,
    cPillarHalfZ: 0.12,
    rearGlass: true,
    rearWiper: false,
    roofCrown: 0.048,
    roofSpoiler: false,
    roofRails: false,
    interiorFloorY: 0.40,
    windshieldBow: 0.035,
  });
  // Vintage Chrome Split-Windshield Center Bar (proud outside bowed center glass)
  chrome.addConnectingBeam([0, 1.03, 0.778], [0, 1.47, 0.478], 0.015, 0.015);
  // Dual upper chrome visor windshield trim
  chrome.addBox(0, 1.475, 0.46, 0.50, 0.015, 0.018);
  // Classic Chrome Side Mirrors mounted forward of A-pillars
  addSideMirrors(asm, 0.56, 1.09, 0.62, 'chrome', 0.85);

  // 5. Iconic Chrome Waterfall Radiator Grille, Flying Wing Mascot & Freestanding Chrome Bullet Headlamps
  // Outer curved chrome waterfall radiator frame + top crest arch
  chrome.addChamferBox(0, 0.70, 1.815, 0.30, 0.32, 0.045, 0.032, [0.4, 0.4, 0.7, 0.7]);
  interior.addChamferBox(0, 0.69, 1.842, 0.25, 0.28, 0.025, 0.015);
  // 9 Vertical chrome waterfall bars curving forward slightly at top/bottom
  for (let b = -4; b <= 4; b++) {
    const bx = b * 0.056;
    const hScale = 1 - Math.abs(b) * 0.035;
    chrome.addBox(bx, 0.695, 1.862, 0.011, 0.275 * hScale, 0.018);
  }
  // Radiator nose badge & classic winged hood ornament!
  gold.addCylinder(0, 0.995, 1.855, 0.042, 0.042, 0.020, 16, 'z');
  chrome.addChamferBox(0, 1.045, 1.76, 0.018, 0.032, 0.085, 0.008, [0.5, 0.5, 0.7, 0.7], -0.18, 0, 0);
  gold.addBox(0, 1.072, 1.72, 0.072, 0.010, 0.036, [0.5, 0.5, 0.7, 0.7], -0.22, 0, 0);

  // Freestanding Vintage Torpedo Bullet Headlamps elevated proudly on chrome brackets
  for (const sign of [-1, 1]) {
    // Support bracket from hood side/radiator flange up to bullet bucket
    chrome.addConnectingBeam([sign * 0.46, 0.76, 1.56], [sign * 0.61, 0.875, 1.56], 0.016, 0.016);
    // Bullet torpedo lamp shell (streamlined chrome teardrop bucket)
    chrome.addCylinder(sign * 0.61, 0.885, 1.52, 0.042, 0.106, 0.22, 24, 'z');
    chrome.addCylinder(sign * 0.61, 0.885, 1.635, 0.114, 0.110, 0.026, 26, 'z');
    halo.addCylinder(sign * 0.61, 0.885, 1.646, 0.100, 0.100, 0.014, 24, 'z');
    lens.addCylinder(sign * 0.61, 0.885, 1.652, 0.082, 0.074, 0.018, 22, 'z');
    // Small classic chrome horn pods below lamps
    chrome.addCylinder(sign * 0.43, 0.50, 1.83, 0.040, 0.055, 0.055, 16, 'z');
  }

  // 6. Full-Width Curved Chrome Bumpers with Overrider Guards + Continental Spare Wheel + Taillights + Exhausts
  // Front Bumper + Overriders + License Plate
  chrome.addChamferBox(0, 0.315, 2.02, 0.83, 0.044, 0.042, 0.018);
  for (const bx of [-0.36, 0.36]) {
    chrome.addChamferBox(bx, 0.335, 2.045, 0.028, 0.095, 0.032, 0.010);
    chrome.addBox(bx, 0.315, 1.93, 0.024, 0.022, 0.11); // Bumper mounting irons
  }
  addJapaneseLicensePlate(asm, 0, 0.325, 2.065, false, false, 0);

  // Rear Bumper + Overriders + Twin Round Ruby Chrome-Bezel Taillights + Twin Chrome Tailpipes
  chrome.addChamferBox(0, 0.325, -1.96, 0.82, 0.044, 0.042, 0.018);
  for (const bx of [-0.40, 0.40]) {
    chrome.addChamferBox(bx, 0.345, -1.985, 0.028, 0.092, 0.032, 0.010);
    chrome.addBox(bx, 0.325, -1.87, 0.024, 0.022, 0.11);
  }
  for (const sign of [-1, 1]) {
    // Fender-mounted vintage ruby bullet taillights
    chrome.addCylinder(sign * 0.68, 0.56, -1.78, 0.042, 0.054, 0.08, 18, 'z');
    tlRed.addCylinder(sign * 0.68, 0.56, -1.825, 0.046, 0.038, 0.025, 18, 'z');
    // Twin gleaming chrome exhaust tips below rear bumper
    chrome.addCylinder(sign * 0.34, 0.215, -1.88, 0.026, 0.026, 0.26, 14, 'z');
  }

  // Continental Rear-Mounted Spare Wheel on the Bustle Trunk + Rear License Plate
  // Bracket + Two-Tone Hard Cover Ring + Whitewall Trim + Chrome Spinner Cap
  chrome.addCylinder(0, 0.72, -1.84, 0.075, 0.075, 0.10, 14, 'z');
  trim.addCylinder(0, 0.72, -1.92, 0.295, 0.295, 0.125, 32, 'z'); // Spare rubber tread outer band
  body.addCylinder(0, 0.72, -1.93, 0.278, 0.278, 0.118, 32, 'z'); // Burgundy painted center cover
  fenderPaint.addCylinder(0, 0.72, -1.968, 0.238, 0.238, 0.052, 30, 'z'); // Cream whitewall accent ring
  chrome.addCylinder(0, 0.72, -1.995, 0.140, 0.125, 0.028, 24, 'z'); // Chrome center dish
  gold.addCylinder(0, 0.72, -2.012, 0.055, 0.055, 0.016, 16, 'z'); // Brass emblem medallion
  // Rear license plate mounted cleanly on left rear bumper bracket
  addJapaneseLicensePlate(asm, -0.50, 0.335, -2.005, true, false, 0);

  // 7. 4 Classic 10-Spoke Wire/Alloy Wheels + Cream Whitewall Rings
  attachFourWheels(asm, frontAxleZ, rearAxleZ, {
    trackX,
    tireR,
    rimR,
    tireW,
    spokes: 10,
    twinSpokes: false,
    deepDish: true,
    caliperColor: false,
    treadGrooves: false,
  });

  // Add Cream Whitewall Sidewall Rings synced to wheel transforms so they roll together cleanly!
  const wwSpecs = [
    ['FR',  trackX, frontAxleZ, false],
    ['FL', -trackX, frontAxleZ, true],
    ['RR',  trackX, rearAxleZ,  false],
    ['RL', -trackX, rearAxleZ,  true],
  ];
  for (const [suffix, tx, tz, isLeft] of wwSpecs) {
    const rot = isLeft ? [0, Math.PI, 0] : [0, 0, 0];
    const wwMeshBuilder = new MeshBuilder(`WheelWhitewall_${suffix}`, 'secondary_paint', [tx, tireR, tz], rot);
    const wGrid = [];
    const rInW = rimR + 0.002;
    const rMidW = lerp(rimR, tireR, 0.35);
    const rOutW = lerp(rimR, tireR, 0.66);
    const xBase = tireW * 0.5 * 0.94;
    const wProf = [
      [xBase - 0.006, rInW],
      [xBase + 0.004, rMidW],
      [xBase - 0.004, rOutW],
    ];
    for (let i = 0; i <= 32; i++) {
      const ang = (i / 32) * Math.PI * 2;
      const c = Math.cos(ang), s = Math.sin(ang);
      wGrid.push(wProf.map(([px, pr], j) => [px, c * pr, s * pr, 0.25 + 0.1 * j, 0.18]));
    }
    wwMeshBuilder.addSmoothGrid(wGrid, true);
    asm.addPart(wwMeshBuilder.build());
  }

  return asm.finalize();
}

