/**
 * High-level reusable sculpted vehicle body shells (passenger/SUV/coupe/pickup & cab-over commercial).
 * Ensures seamless corner transitions, recessed grille pockets, wrap-around bumpers,
 * carved wheel arches, and zero-gap connection to cabin greenhouses.
 */
import {
  lerp,
  clamp,
  smoothstep,
  archCutoutBottomY,
  buildAxleZStations,
  buildWheelArchesAndWells,
} from './mesh-core.js';

/**
 * Builds a complete sculpted lower body (sides, hood, wrap-around nose/tail, bumpers,
 * optional sedan trunk deck, wheel arches, wheel wells, rocker cladding, and door seams).
 */
export function buildSculptedBodyShell(asm, cfg) {
  const {
    zFront,
    zRear,
    zCowl,
    zTail,
    frontAxleZ,
    rearAxleZ,
    wheelY,
    archR,
    halfW,
    trackX = halfW - 0.06,
    sillY = 0.24,
    yHoodFront = 0.78,
    yCowl = 0.98,
    yBeltRear = 1.02,
    yTail = yBeltRear,
    bumperTopY = 0.48,
    hoodCrown = 0.032,
    noseTipZ = zFront,
    tailTipZ = zRear,
    bodyMat = 'body_paint',
    rearUpperMat = bodyMat,
    deckMat = rearUpperMat,
    hoodMat = bodyMat,
    bumperMat = 'trim_matte',
    flareMat = 'trim_matte',
    flareOut = 0.048,
    grilleRecess = true,
    grilleWidth = 0.35,
    grilleYMin = 0.58,
    grilleYMax = 0.78,
    trunkOpenBed = false,
    doorLineZs = [],
    handleZs = [],
    handleY = 0.88,
  } = cfg;

  const zFrontArch = frontAxleZ + archR;
  const zRearArch = rearAxleZ - archR;
  const noseSpan = Math.max(0.14, noseTipZ - zFrontArch);
  const tailSpan = Math.max(0.12, zRearArch - tailTipZ);

  const frontArcXZ = (theta, expand = 0) => {
    const s = Math.sin(theta), c = Math.cos(theta);
    return [
      Math.sign(s) * Math.pow(Math.abs(s), 0.85) * (halfW - 0.025 + expand),
      zFrontArch + Math.pow(Math.max(0, c), 0.82) * (noseSpan + expand),
    ];
  };

  const rearArcXZ = (theta, expand = 0) => {
    const s = Math.sin(theta), c = Math.cos(theta);
    const expX = trunkOpenBed ? 0.38 : 0.82;
    const expZ = trunkOpenBed ? 0.42 : 0.80;
    return [
      Math.sign(s) * Math.pow(Math.abs(s), expX) * (halfW - 0.025 + expand),
      zRearArch - Math.pow(Math.max(0, c), expZ) * (tailSpan + expand),
    ];
  };

  const beltAtZ = (z) => {
    if (z >= zCowl) {
      const t = clamp((z - zCowl) / Math.max(0.01, noseTipZ - zCowl), 0, 1);
      return lerp(yCowl, yHoodFront, Math.pow(t, 1.35));
    }
    const t = clamp((zCowl - z) / Math.max(0.01, zCowl - tailTipZ), 0, 1);
    return lerp(yCowl, yBeltRear, t);
  };

  const halfWAtZ = (z) => {
    let w = halfW;
    if (z > zFrontArch - 0.08) {
      const t = clamp((z - (zFrontArch - 0.08)) / (noseSpan + 0.08), 0, 1);
      w *= Math.pow(1 - Math.pow(t, 2.3), 0.36);
      w = Math.max(w, halfW * 0.56);
    } else if (z < zRearArch + 0.08) {
      const t = clamp(((zRearArch + 0.08) - z) / (tailSpan + 0.08), 0, 1);
      w *= Math.pow(1 - Math.pow(t, 2.4), 0.34);
      w = Math.max(w, halfW * 0.64);
    }
    return w;
  };

  const body = asm.part('BodyShell', bodyMat);
  const hood = asm.part('BodyShell', hoodMat);
  const rearUpper = asm.part('BodyShell', rearUpperMat);
  const rearDeck = asm.part('RearDeck', deckMat);
  const trim = asm.part('TrimMatte', 'trim_matte');
  const bumper = asm.part('Bumpers', bumperMat);

  // 1. Side Skins (seamlessly spanning [zRearArch, zFrontArch])
  const zStations = buildAxleZStations(zFrontArch, zRearArch, frontAxleZ, rearAxleZ, archR, [
    zCowl,
    zTail,
    lerp(zFrontArch, zCowl, 0.5),
    0,
    ...doorLineZs,
  ]);

  for (const sign of [1, -1]) {
    const grid = [];
    for (const z of zStations) {
      const yb = archCutoutBottomY(z, sillY, frontAxleZ, rearAxleZ, wheelY, archR);
      const yt = beltAtZ(z);
      const hw = halfWAtZ(z);
      const col = [];
      for (let j = 0; j <= 7; j++) {
        const v = j / 7;
        const y = lerp(yb, yt, v);
        const bulge = Math.sin(v * Math.PI) * 0.022 - (1 - v) * 0.022 - v * v * 0.024;
        const uTex = sign > 0
          ? lerp(0.03, 0.47, (zFrontArch - z) / Math.max(0.1, zFrontArch - zRearArch))
          : lerp(0.97, 0.53, (zFrontArch - z) / Math.max(0.1, zFrontArch - zRearArch));
        col.push([sign * (hw + bulge), y, z, uTex, lerp(0.06, 0.42, v)]);
      }
      grid.push(col);
    }
    body.addSmoothGrid(grid, sign < 0);
  }

  // 2. Hood Deck (from noseTipZ back to zCowl)
  const hoodZ = [];
  for (let i = 0; i <= 8; i++) {
    const t = i / 8;
    hoodZ.push(lerp(noseTipZ - 0.015, zCowl, Math.pow(t, 1.1)));
  }
  const hoodGrid = [];
  for (const z of hoodZ) {
    let hw = halfWAtZ(z) - 0.024;
    if (z > zFrontArch) {
      const t = clamp((z - zFrontArch) / Math.max(0.01, noseSpan - 0.004), 0, 0.992);
      const c = Math.pow(t, 1 / 0.82);
      const s = Math.sqrt(Math.max(0.02, 1 - c * c));
      hw = Math.pow(s, 0.85) * (halfW - 0.036);
    }
    const yt = beltAtZ(z);
    const col = [];
    for (let j = 0; j <= 12; j++) {
      const t = j / 12, xn = (t - 0.5) * 2;
      const crown = (1 - xn * xn) * hoodCrown * smoothstep(noseTipZ, zFrontArch, z);
      const y = yt + crown - Math.pow(Math.abs(xn), 5) * 0.014;
      col.push([xn * hw, y, z, lerp(0.08, 0.45, t), lerp(0.52, 0.72, (noseTipZ - z) / Math.max(0.1, noseTipZ - zCowl))]);
    }
    hoodGrid.push(col);
  }
  hood.addSmoothGrid(hoodGrid, true);

  // 3. Wrap-Around Front Painted Fascia
  const frontRows = 6, frontCols = 18, frontGrid = [];
  for (let i = 0; i < frontRows; i++) {
    const v = i / (frontRows - 1), col = [];
    for (let j = 0; j <= frontCols; j++) {
      const t = j / frontCols;
      const theta = lerp(-Math.PI * 0.5, Math.PI * 0.5, t);
      const cornerT = Math.abs(theta) / (Math.PI * 0.5);
      const yTop = lerp(yHoodFront, beltAtZ(zFrontArch), Math.pow(cornerT, 1.8));
      const yBot = lerp(bumperTopY, bumperTopY + 0.01, cornerT);
      const y = lerp(yTop, yBot, v);
      const bulge = Math.sin(v * Math.PI) * 0.014 - (1 - v) * 0.010;
      let [x, z] = frontArcXZ(theta, bulge);
      if (grilleRecess && Math.abs(x) < grilleWidth + 0.02 && y > grilleYMin && y < grilleYMax) {
        const gMask = smoothstep(grilleWidth + 0.02, grilleWidth - 0.04, Math.abs(x))
          * smoothstep(grilleYMin, grilleYMin + 0.035, y)
          * smoothstep(grilleYMax, grilleYMax - 0.035, y);
        z -= 0.028 * gMask;
      }
      col.push([x, y, z, lerp(0.54, 0.94, t), lerp(0.68, 0.52, v)]);
    }
    frontGrid.push(col);
  }
  body.addSmoothGrid(frontGrid, false);

  // 4. Wrap-Around Front Bumper
  const fBumpProf = [
    [sillY - 0.008, -0.022],
    [sillY + 0.025,  0.024],
    [bumperTopY - 0.035, 0.028],
    [bumperTopY + 0.005, 0.012],
    [bumperTopY + 0.005, -0.024],
  ];
  const fBumpGrid = [];
  for (let i = 0; i < fBumpProf.length; i++) {
    const [y, exp] = fBumpProf[i], col = [];
    for (let j = 0; j <= 20; j++) {
      const t = j / 20;
      const [x, z] = frontArcXZ(lerp(-Math.PI * 0.5, Math.PI * 0.5, t), exp);
      col.push([x, y, z, lerp(0.55, 0.92, t), lerp(0.50, 0.62, i / 4)]);
    }
    fBumpGrid.push(col);
  }
  bumper.addSmoothGrid(fBumpGrid, true);

  // 5. Wrap-Around Rear Fascia + Rear Bumper
  const rearRows = 6, rearCols = 16, rearGrid = [];
  for (let i = 0; i < rearRows; i++) {
    const v = i / (rearRows - 1), col = [];
    for (let j = 0; j <= rearCols; j++) {
      const t = j / rearCols;
      const theta = lerp(-Math.PI * 0.5, Math.PI * 0.5, t);
      const cornerT = Math.abs(theta) / (Math.PI * 0.5);
      const yTop = lerp(yBeltRear, beltAtZ(zRearArch), cornerT);
      const y = lerp(yTop, bumperTopY - 0.005, v);
      const [x, z] = rearArcXZ(theta, Math.sin(v * Math.PI) * 0.012);
      col.push([x, y, z, lerp(0.54, 0.94, t), lerp(0.95, 0.76, v)]);
    }
    rearGrid.push(col);
  }
  rearUpper.addSmoothGrid(rearGrid, true);

  const rBumpProf = [
    [sillY - 0.005, -0.020],
    [sillY + 0.028,  0.022],
    [bumperTopY - 0.035, 0.026],
    [bumperTopY,     0.010],
    [bumperTopY,    -0.024],
  ];
  const rBumpGrid = [];
  for (let i = 0; i < rBumpProf.length; i++) {
    const [y, exp] = rBumpProf[i], col = [];
    for (let j = 0; j <= 18; j++) {
      const t = j / 18;
      const [x, z] = rearArcXZ(lerp(-Math.PI * 0.5, Math.PI * 0.5, t), exp);
      col.push([x, y, z, lerp(0.55, 0.92, t), lerp(0.76, 0.84, i / 4)]);
    }
    rBumpGrid.push(col);
  }
  bumper.addSmoothGrid(rBumpGrid, false);

  // 6. Optional Rear Deck (Sedan Trunk Lid or Pickup Open Cargo Bed)
  if (zTail - tailTipZ > 0.22) {
    if (!trunkOpenBed) {
      // Polar-interpolated trunk lid connecting straight zTail cleanly to exact rearArcXZ curve
      const deckRows = 6;
      const deckCols = 16;
      const deckGrid = [];
      for (let i = 0; i < deckRows; i++) {
        const v = i / (deckRows - 1);
        const yBase = lerp(yTail, yBeltRear, v);
        const col = [];
        for (let j = 0; j <= deckCols; j++) {
          const t = j / deckCols;
          const theta = lerp(-Math.PI * 0.5, Math.PI * 0.5, t);
          const [rx, rz] = rearArcXZ(theta, 0.002);
          const fx = lerp(-(halfW - 0.045), halfW - 0.045, t);
          const fz = zTail + 0.03;
          const x = lerp(fx, rx, v);
          const z = lerp(fz, rz, v);
          const xn = (t - 0.5) * 2;
          const crown = (1 - xn * xn) * 0.015 * (1 - v * 0.4);
          col.push([x, yBase + crown, z, lerp(0.10, 0.44, t), lerp(0.84, 0.96, v)]);
        }
        deckGrid.push(col);
      }
      rearDeck.addSmoothGrid(deckGrid, true);
    } else {
      // Watertight open cargo bed: inner tub tucked cleanly inside squared pickup corners
      const bedBackZ = tailTipZ + 0.12;
      const bedLen = Math.max(0.25, (zTail - bedBackZ) * 0.5);
      const bedMidZ = (zTail + bedBackZ) * 0.5;
      const bedInnerW = halfW - 0.175;
      const bedFloorY = yBeltRear - 0.36;
      const bedWallH = (yBeltRear - bedFloorY) * 0.5;
      const bedWallMidY = (yBeltRear + bedFloorY) * 0.5;

      // Inner bed tub (floor + front bulkhead + side walls + rear tailgate inner wall)
      trim.addBox(0, bedFloorY, bedMidZ, bedInnerW + 0.02, 0.025, bedLen + 0.02, [0.4, 0.4, 0.5, 0.5]);
      trim.addBox(0, bedWallMidY, zTail - 0.02, bedInnerW + 0.02, bedWallH, 0.025);
      trim.addBox(0, bedWallMidY, bedBackZ, bedInnerW + 0.02, bedWallH, 0.025);
      for (const sign of [-1, 1]) {
        trim.addBox(sign * (bedInnerW + 0.015), bedWallMidY, bedMidZ, 0.022, bedWallH, bedLen);
      }

      // Top rim cap connecting straight sides [zTail -> zRearArch] + curved rearArcXZ seamlessly to inner bed!
      const sideRailEndZ = zRearArch + 0.01;
      const sideRailLen = Math.max(0.10, (zTail - sideRailEndZ) * 0.5);
      const sideRailMidZ = (zTail + sideRailEndZ) * 0.5;
      for (const sign of [-1, 1]) {
        body.addBox(sign * (halfW - 0.095), yBeltRear - 0.016, sideRailMidZ, 0.078, 0.020, sideRailLen);
        trim.addBox(sign * (halfW - 0.080), yBeltRear + 0.008, sideRailMidZ, 0.044, 0.010, sideRailLen);
      }

      const rimCols = 20;
      const rimGrid = [[], []];
      for (let j = 0; j <= rimCols; j++) {
        const t = j / rimCols;
        const theta = lerp(-Math.PI * 0.5, Math.PI * 0.5, t);
        const [ox, oz] = rearArcXZ(theta, 0.002);
        let ix, iz;
        if (t < 0.28) {
          const lt = t / 0.28;
          ix = -bedInnerW;
          iz = lerp(zRearArch, bedBackZ, lt);
        } else if (t > 0.72) {
          const rt = (t - 0.72) / 0.28;
          ix = bedInnerW;
          iz = lerp(bedBackZ, zRearArch, rt);
        } else {
          const bt = (t - 0.28) / 0.44;
          ix = lerp(-bedInnerW, bedInnerW, bt);
          iz = bedBackZ;
        }
        rimGrid[0].push([ix, yBeltRear, iz, lerp(0.12, 0.42, t), 0.86]);
        rimGrid[1].push([ox, yBeltRear, oz, lerp(0.12, 0.42, t), 0.95]);
      }
      body.addSmoothGrid(rimGrid, true);
      trim.addBox(0, yBeltRear + 0.010, (bedBackZ + tailTipZ) * 0.5, bedInnerW * 0.88, 0.010, Math.max(0.03, (bedBackZ - tailTipZ) * 0.42));
    }
  }

  // 7. Wheel Arches, Wheel Wells, Underbody Floor, Rocker Cladding, Door Lines & Handles
  buildWheelArchesAndWells(asm, {
    frontAxleZ,
    rearAxleZ,
    wheelY,
    archR,
    halfW,
    sillY,
    trackX,
    flareMat,
    flareOut,
  });

  const rockerHalfL = Math.max(0.25, (frontAxleZ - archR - (rearAxleZ + archR)) * 0.5);
  const rockerMidZ = ((frontAxleZ - archR) + (rearAxleZ + archR)) * 0.5;
  const floorHalfL = Math.max(0.8, (zFrontArch - zRearArch) * 0.48);
  const floorMidZ = (zFrontArch + zRearArch) * 0.5;
  trim.addBox(0, sillY - 0.02, floorMidZ, Math.max(0.40, trackX - 0.18), 0.035, floorHalfL);

  for (const sign of [-1, 1]) {
    trim.addBox(sign * (halfW - 0.008), sillY + 0.055, rockerMidZ, 0.034, 0.08, rockerHalfL, [0.18, 0.08, 0.38, 0.14]);
    for (const dz of doorLineZs) {
      const yb = archCutoutBottomY(dz, sillY, frontAxleZ, rearAxleZ, wheelY, archR) + 0.04;
      const yt = beltAtZ(dz) - 0.02;
      if (yt > yb + 0.12) {
        trim.addBox(sign * (halfW + 0.003), (yb + yt) * 0.5, dz, 0.007, (yt - yb) * 0.5, 0.005);
      }
    }
    for (const hz of handleZs) {
      trim.addChamferBox(sign * (halfW + 0.015), handleY, hz, 0.018, 0.016, 0.062, 0.005, [0.2, 0.28, 0.3, 0.32]);
    }
  }

  return { frontArcXZ, rearArcXZ, halfWAtZ, beltAtZ };
}

/**
 * Builds a sleek cab-over forward truck/van cab (used for Fire Truck, Garbage Truck, Delivery Van)
 * with curved windshield, watertight side & safety windows, interior dash/seats, and grille.
 */
export function buildCabOverFront(asm, cfg) {
  const {
    zFront,
    zBack,
    frontAxleZ,
    wheelY,
    archR,
    halfW,
    trackX = halfW - 0.08,
    sillY = 0.42,
    yBelt = 1.24,
    yRoof = 2.18,
    cabMat = 'body_paint',
    roofMat = cabMat,
    bumperMat = 'trim_matte',
    flareMat = 'trim_matte',
    grilleMat = 'chrome',
    safetySideWindow = false,
  } = cfg;

  const cab = asm.part('CabBody', cabMat);
  const roof = asm.part('CabRoof', roofMat);
  const trim = asm.part('TrimMatte', 'trim_matte');
  const bumper = asm.part('FrontBumper', bumperMat);
  const glass = asm.part('WindowsGlass', 'glass');
  const interior = asm.part('CabinInterior', 'interior_dark');
  const chrome = asm.part('ChromeAccents', grilleMat);

  const zMid = (zFront + zBack) * 0.5;
  const cabHalfL = (zFront - zBack) * 0.5;

  // 1. Lower cab sides with wheel arch cutout
  const zStations = buildAxleZStations(zFront - 0.06, zBack, frontAxleZ, -99, archR, [lerp(zFront, zBack, 0.5)]);
  for (const sign of [1, -1]) {
    const grid = [];
    for (const z of zStations) {
      const yb = archCutoutBottomY(z, sillY, frontAxleZ, -99, wheelY, archR);
      const col = [];
      for (let j = 0; j <= 5; j++) {
        const v = j / 5;
        const y = lerp(yb, yBelt, v);
        const x = sign * (halfW + Math.sin(v * Math.PI) * 0.015 - (1 - v) * 0.018);
        col.push([x, y, z, sign > 0 ? lerp(0.04, 0.44, (zFront - z) / (zFront - zBack)) : lerp(0.96, 0.56, (zFront - z) / (zFront - zBack)), lerp(0.08, 0.42, v)]);
      }
      grid.push(col);
    }
    cab.addSmoothGrid(grid, sign < 0);
  }

  // Front fascia (from yBelt down to sillY + 0.16)
  const fGrid = [];
  const frontYTop = yBelt + 0.02;
  const frontYBot = sillY + 0.18;
  for (let i = 0; i <= 5; i++) {
    const v = i / 5, y = lerp(frontYTop, frontYBot, v), col = [];
    for (let j = 0; j <= 12; j++) {
      const t = j / 12, xn = (t - 0.5) * 2;
      const x = xn * (halfW - 0.018);
      const z = zFront - 0.06 + (1 - Math.pow(Math.abs(xn), 3.0)) * 0.075;
      col.push([x, y, z, lerp(0.55, 0.92, t), lerp(0.68, 0.52, v)]);
    }
    fGrid.push(col);
  }
  cab.addSmoothGrid(fGrid, false);

  // Heavy wrap-around commercial front bumper
  bumper.addChamferBox(0, sillY + 0.08, zFront - 0.01, halfW + 0.015, 0.115, 0.085, 0.02, [0.55, 0.5, 0.92, 0.62]);
  trim.addBox(0, sillY + 0.05, zFront + 0.072, halfW * 0.52, 0.042, 0.014);

  // Rear cab back wall (completely watertight!)
  cab.addBox(0, (sillY + yRoof) * 0.5, zBack + 0.03, halfW - 0.02, (yRoof - sillY) * 0.5, 0.035);

  // 2. Front & Side Pillars + Rubber Window Seals + Roof Cap
  const zRoofF = zFront - 0.14;
  const wRoof = halfW - 0.07;
  for (const sign of [-1, 1]) {
    // Front A-pillar
    cab.addConnectingBeam([sign * (halfW - 0.04), yBelt - 0.02, zFront - 0.05], [sign * (wRoof - 0.02), yRoof, zRoofF], 0.045, 0.052);
    // Rear cab corner pillar
    cab.addConnectingBeam([sign * (halfW - 0.04), yBelt - 0.02, zBack + 0.07], [sign * (wRoof - 0.02), yRoof, zBack + 0.07], 0.05, 0.08);
    // Door shut line & chrome grab handle
    trim.addBox(sign * (halfW + 0.005), (sillY + yBelt) * 0.5, zBack + 0.10, 0.008, (yBelt - sillY) * 0.45, 0.006);
    chrome.addCylinder(sign * (halfW + 0.018), yBelt - 0.18, zBack + 0.16, 0.012, 0.012, 0.34, 10, 'y');
    trim.addChamferBox(sign * (halfW + 0.015), yBelt - 0.18, zBack + 0.25, 0.018, 0.022, 0.055, 0.005);

    if (safetySideWindow) {
      // Lower visibility door notch window seal
      trim.addBox(sign * (halfW - 0.005), yBelt - 0.12, zFront - 0.26, 0.02, 0.14, 0.16);
      glass.addBox(sign * (halfW - 0.012), yBelt - 0.12, zFront - 0.26, 0.016, 0.11, 0.13);
    }
  }

  // Roof dome + header seals
  roof.addChamferBox(0, yRoof + 0.035, (zRoofF + zBack) * 0.5, wRoof + 0.02, 0.05, (zRoofF - zBack) * 0.5 + 0.04, 0.03, [0.1, 0.74, 0.44, 0.94]);
  trim.addBox(0, yBelt + 0.01, zFront - 0.03, halfW - 0.04, 0.022, 0.045);
  trim.addBox(0, yRoof - 0.01, zRoofF, wRoof - 0.02, 0.022, 0.045);

  // 3. Watertight Windshield & Side Glass + Dark Interior Dash/Seats
  const wsGrid = [];
  for (let i = 0; i <= 4; i++) {
    const v = i / 4, y = lerp(yBelt - 0.01, yRoof + 0.01, v), zB = lerp(zFront - 0.025, zRoofF + 0.01, v), hw = lerp(halfW - 0.03, wRoof - 0.02, v), col = [];
    for (let j = 0; j <= 10; j++) {
      const t = j / 10, xn = (t - 0.5) * 2;
      col.push([xn * hw, y, zB + (1 - xn * xn) * 0.038, lerp(0.55, 0.92, t), lerp(0.52, 0.70, v)]);
    }
    wsGrid.push(col);
  }
  glass.addSmoothGrid(wsGrid, true);

  for (const sign of [-1, 1]) {
    const sGrid = [];
    for (let i = 0; i <= 3; i++) {
      const u = i / 3, zB = lerp(zFront - 0.05, zBack + 0.05, u), zT = lerp(zRoofF, zBack + 0.05, u), col = [];
      for (let j = 0; j <= 3; j++) {
        const v = j / 3;
        col.push([sign * lerp(halfW - 0.035, wRoof - 0.03, v), lerp(yBelt - 0.01, yRoof + 0.01, v), lerp(zB, zT, v), sign > 0 ? lerp(0.1, 0.4, u) : lerp(0.9, 0.6, u), lerp(0.32, 0.45, v)]);
      }
      sGrid.push(col);
    }
    glass.addSmoothGrid(sGrid, sign < 0);
    trim.addBox(sign * (halfW - 0.015), yBelt + 0.012, zMid, 0.02, 0.018, cabHalfL - 0.05);
  }

  // Wipers
  trim.addBox(-0.28, yBelt + 0.022, zFront + 0.012, 0.25, 0.012, 0.014, [0.5, 0.5, 0.6, 0.6], 0.1, 0.05, -0.06);
  trim.addBox( 0.28, yBelt + 0.022, zFront + 0.012, 0.25, 0.012, 0.014, [0.5, 0.5, 0.6, 0.6], 0.1, -0.05, -0.06);

  // Dark Interior (Dash, wheel, seats)
  interior.addBox(0, sillY + 0.35, zMid, halfW - 0.12, 0.05, cabHalfL - 0.08);
  interior.addChamferBox(0, yBelt - 0.10, zFront - 0.18, halfW - 0.12, 0.14, 0.16, 0.02);
  interior.addCylinder(0.36, yBelt + 0.02, zFront - 0.32, 0.15, 0.15, 0.025, 18, 'z');
  for (const sx of [-0.36, 0.36]) {
    interior.addChamferBox(sx, yBelt - 0.14, zBack + 0.28, 0.19, 0.14, 0.19, 0.02);
    interior.addChamferBox(sx, yBelt + 0.15, zBack + 0.16, 0.18, 0.28, 0.08, 0.02);
    interior.addChamferBox(sx, yBelt + 0.48, zBack + 0.15, 0.10, 0.09, 0.05, 0.015);
  }

  // Wheel arches & wells on front axle only
  buildWheelArchesAndWells(asm, {
    frontAxleZ,
    rearAxleZ: null,
    wheelY,
    archR,
    halfW,
    sillY,
    trackX,
    flareMat,
    flareOut: 0.04,
  });
}
