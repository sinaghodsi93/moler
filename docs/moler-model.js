import * as THREE from "https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js";

/**
 * Procedural 3D reconstruction of Moler from the 3-view turnaround sheet
 * (Assets/MolerTurnaround3D.jpg: Front, Side, Back).
 *
 * Structured as an editable factory returning a THREE.Group with named pivots
 * in `root.userData.sculptRuntime` (headPivot, orbitalRing, brushPivot, eyes).
 */

function makeFurTextures() {
  const size = 512;
  const colorCanvas = document.createElement("canvas");
  colorCanvas.width = size;
  colorCanvas.height = size;
  const cctx = colorCanvas.getContext("2d");

  const bumpCanvas = document.createElement("canvas");
  bumpCanvas.width = size;
  bumpCanvas.height = size;
  const bctx = bumpCanvas.getContext("2d");

  // Warm dark-brown fur base matching turnaround
  cctx.fillStyle = "#3c312c";
  cctx.fillRect(0, 0, size, size);
  bctx.fillStyle = "#808080";
  bctx.fillRect(0, 0, size, size);

  // Subtle tonal shading from crown to base
  const grad = cctx.createLinearGradient(0, 0, 0, size);
  grad.addColorStop(0.0, "rgba(110, 92, 82, 0.25)");
  grad.addColorStop(0.5, "rgba(62, 50, 44, 0.0)");
  grad.addColorStop(1.0, "rgba(24, 18, 16, 0.35)");
  cctx.fillStyle = grad;
  cctx.fillRect(0, 0, size, size);

  // Fine directional plush fur strands
  for (let i = 0; i < 6500; i++) {
    const x = Math.random() * size;
    const y = Math.random() * size;
    const len = 8 + Math.random() * 14;
    const drift = (Math.random() - 0.5) * 3.2;
    const shade = Math.random();

    cctx.strokeStyle =
      shade > 0.65
        ? `rgba(118, 99, 89, ${0.18 + Math.random() * 0.22})`
        : shade > 0.3
          ? `rgba(74, 60, 54, ${0.22 + Math.random() * 0.2})`
          : `rgba(34, 26, 23, ${0.24 + Math.random() * 0.22})`;
    cctx.lineWidth = 0.7 + Math.random() * 1.1;
    cctx.beginPath();
    cctx.moveTo(x, y);
    cctx.lineTo(x + drift, y + len);
    cctx.stroke();

    const bVal = Math.floor(90 + shade * 130);
    bctx.strokeStyle = `rgb(${bVal},${bVal},${bVal})`;
    bctx.lineWidth = 1.0;
    bctx.beginPath();
    bctx.moveTo(x, y);
    bctx.lineTo(x + drift, y + len);
    bctx.stroke();
  }

  const map = new THREE.CanvasTexture(colorCanvas);
  map.wrapS = THREE.RepeatWrapping;
  map.wrapT = THREE.RepeatWrapping;
  map.repeat.set(2, 2);
  map.colorSpace = THREE.SRGBColorSpace;

  const bumpMap = new THREE.CanvasTexture(bumpCanvas);
  bumpMap.wrapS = THREE.RepeatWrapping;
  bumpMap.wrapT = THREE.RepeatWrapping;
  bumpMap.repeat.set(2, 2);

  return { map, bumpMap };
}

function makeBrushedMetalTexture() {
  const size = 256;
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d");
  ctx.fillStyle = "#b8c4cf";
  ctx.fillRect(0, 0, size, size);

  for (let y = 0; y < size; y++) {
    const v = 172 + Math.floor((Math.random() - 0.5) * 26);
    ctx.fillStyle = `rgb(${v},${v + 5},${v + 12})`;
    ctx.fillRect(0, y, size, 1);
  }

  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function makeMuzzleTexture() {
  const size = 256;
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d");
  const g = ctx.createRadialGradient(size * 0.5, size * 0.48, 12, size * 0.5, size * 0.5, size * 0.5);
  g.addColorStop(0.0, "#d8b4aa");
  g.addColorStop(0.45, "#a9897f");
  g.addColorStop(0.8, "#5c4a43");
  g.addColorStop(1.0, "#3d312c");
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, size, size);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export function createMolerSculpt() {
  const root = new THREE.Group();
  root.name = "MolerHeroSculpt";

  const { map: furMap, bumpMap: furBump } = makeFurTextures();
  const metalMap = makeBrushedMetalTexture();
  const muzzleMap = makeMuzzleTexture();

  // Shared PBR Materials calibrated against turnaround Front/Side/Back
  const furMat = new THREE.MeshPhysicalMaterial({
    map: furMap,
    bumpMap: furBump,
    bumpScale: 0.022,
    roughness: 0.86,
    metalness: 0.02,
    sheen: 0.9,
    sheenRoughness: 0.62,
    sheenColor: new THREE.Color(0x8c756b)
  });

  const muzzleMat = new THREE.MeshPhysicalMaterial({
    map: muzzleMap,
    bumpMap: furBump,
    bumpScale: 0.008,
    roughness: 0.72,
    sheen: 0.55,
    sheenColor: new THREE.Color(0xf0ccc2)
  });

  const skinPinkMat = new THREE.MeshPhysicalMaterial({
    color: 0xe68b96,
    roughness: 0.36,
    metalness: 0.02,
    clearcoat: 0.45,
    clearcoatRoughness: 0.35
  });

  const noseMat = new THREE.MeshPhysicalMaterial({
    color: 0xf4939f,
    roughness: 0.22,
    metalness: 0.0,
    clearcoat: 0.9,
    clearcoatRoughness: 0.16
  });

  const aluminumMat = new THREE.MeshPhysicalMaterial({
    color: 0xc2ced8,
    map: metalMap,
    metalness: 0.86,
    roughness: 0.25,
    clearcoat: 0.35,
    clearcoatRoughness: 0.22
  });

  const darkAnodizedMat = new THREE.MeshStandardMaterial({
    color: 0x0b1019,
    metalness: 0.65,
    roughness: 0.42
  });

  const goggleFrameMat = new THREE.MeshPhysicalMaterial({
    color: 0x5cc4d8,
    metalness: 0.18,
    roughness: 0.16,
    clearcoat: 1.0,
    clearcoatRoughness: 0.1,
    transmission: 0.32,
    transparent: true,
    opacity: 0.95
  });

  const goggleLensMat = new THREE.MeshPhysicalMaterial({
    color: 0xa2f4fb,
    emissive: 0x18888a,
    emissiveIntensity: 0.28,
    metalness: 0.05,
    roughness: 0.05,
    transmission: 0.78,
    ior: 1.48,
    thickness: 0.22,
    clearcoat: 1.0,
    transparent: true,
    opacity: 0.88
  });

  const strapMat = new THREE.MeshStandardMaterial({
    color: 0x262b33,
    roughness: 0.82,
    metalness: 0.08
  });

  const brushHandleMat = new THREE.MeshPhysicalMaterial({
    color: 0x7ef2e6,
    emissive: 0x1fc4b2,
    emissiveIntensity: 0.42,
    roughness: 0.12,
    metalness: 0.05,
    transmission: 0.55,
    transparent: true,
    opacity: 0.92,
    clearcoat: 1.0
  });

  const bristleMat = new THREE.MeshPhysicalMaterial({
    color: 0xbefcf4,
    emissive: 0x4df5dd,
    emissiveIntensity: 0.85,
    roughness: 0.3,
    transparent: true,
    opacity: 0.92
  });

  /* --------------------------------------------------------------------------
   * 1. MACHINED ANODIZED ALUMINUM MAC DRIVE PORTAL BASE (Front/Side/Back exact)
   * -------------------------------------------------------------------------- */
  const baseGroup = new THREE.Group();
  baseGroup.name = "MacDriveBase";
  baseGroup.position.y = -0.92;
  root.add(baseGroup);

  // Precision lathe profile: bottom foot -> flared lower skirt -> recessed vent band -> tapered upper collar -> beveled portal lip -> inner dark well
  const baseProfile = [
    new THREE.Vector2(0.0, 0.0),
    new THREE.Vector2(1.24, 0.0),
    new THREE.Vector2(1.28, 0.05),
    new THREE.Vector2(1.26, 0.14),
    new THREE.Vector2(1.16, 0.18),
    new THREE.Vector2(1.12, 0.52),
    new THREE.Vector2(1.17, 0.56),
    new THREE.Vector2(1.10, 0.72),
    new THREE.Vector2(1.04, 0.76),
    new THREE.Vector2(0.86, 0.76),
    new THREE.Vector2(0.82, 0.72),
    new THREE.Vector2(0.82, 0.20),
    new THREE.Vector2(0.0, 0.20)
  ];
  const baseBody = new THREE.Mesh(new THREE.LatheGeometry(baseProfile, 84), aluminumMat);
  baseGroup.add(baseBody);

  // Recessed matte dark inner portal ring & well floor
  const wellRing = new THREE.Mesh(new THREE.TorusGeometry(0.86, 0.045, 16, 72), darkAnodizedMat);
  wellRing.rotation.x = Math.PI / 2;
  wellRing.position.y = 0.73;
  baseGroup.add(wellRing);

  const wellFloor = new THREE.Mesh(new THREE.CylinderGeometry(0.83, 0.83, 0.06, 48), darkAnodizedMat);
  wellFloor.position.y = 0.56;
  baseGroup.add(wellFloor);

  // Dark recessed vent drum behind heatsink fins
  const ventDrum = new THREE.Mesh(new THREE.CylinderGeometry(1.125, 1.155, 0.36, 72), darkAnodizedMat);
  ventDrum.position.y = 0.35;
  baseGroup.add(ventDrum);

  // 56 vertical anodized heatsink fins matching Front, Side, and Back turnaround views
  const FIN_COUNT = 56;
  const finGeo = new THREE.BoxGeometry(0.022, 0.33, 0.055);
  const finMat = new THREE.MeshStandardMaterial({ color: 0x161c26, metalness: 0.75, roughness: 0.34 });
  const fins = new THREE.InstancedMesh(finGeo, finMat, FIN_COUNT);
  const finDummy = new THREE.Object3D();
  for (let i = 0; i < FIN_COUNT; i++) {
    const a = (i / FIN_COUNT) * Math.PI * 2;
    const r = 1.15;
    finDummy.position.set(Math.cos(a) * r, 0.35, Math.sin(a) * r);
    finDummy.rotation.set(0, -a + Math.PI / 2, 0);
    finDummy.updateMatrix();
    fins.setMatrixAt(i, finDummy.matrix);
  }
  fins.instanceMatrix.needsUpdate = true;
  baseGroup.add(fins);

  /* --------------------------------------------------------------------------
   * 2. WIDE BEVELED FROSTED-GLASS ORBITAL RING (exact tilted ribbon profile)
   * -------------------------------------------------------------------------- */
  const orbitalPivot = new THREE.Group();
  orbitalPivot.name = "FrostedOrbitalRing";
  orbitalPivot.position.set(0, -0.44, 0);
  orbitalPivot.rotation.set(0.18, 0, 0.28);
  root.add(orbitalPivot);

  const ringProfile = [
    new THREE.Vector2(1.42, -0.10),
    new THREE.Vector2(1.68, -0.10),
    new THREE.Vector2(1.73, -0.06),
    new THREE.Vector2(1.73, 0.06),
    new THREE.Vector2(1.68, 0.10),
    new THREE.Vector2(1.42, 0.10),
    new THREE.Vector2(1.37, 0.06),
    new THREE.Vector2(1.37, -0.06),
    new THREE.Vector2(1.42, -0.10)
  ];
  const frostedRingMat = new THREE.MeshPhysicalMaterial({
    color: 0xd8f8f5,
    emissive: 0x1ec8b5,
    emissiveIntensity: 0.14,
    metalness: 0.06,
    roughness: 0.16,
    transmission: 0.72,
    ior: 1.46,
    thickness: 0.45,
    clearcoat: 1.0,
    clearcoatRoughness: 0.12,
    transparent: true,
    opacity: 0.86
  });
  const orbitalRingMesh = new THREE.Mesh(new THREE.LatheGeometry(ringProfile, 96), frostedRingMat);
  orbitalPivot.add(orbitalRingMesh);

  // Subtle internal mint sparkle dust flowing inside the frosted ring
  const ringSparkleCount = 120;
  const sparkPos = new Float32Array(ringSparkleCount * 3);
  for (let i = 0; i < ringSparkleCount; i++) {
    const a = (i / ringSparkleCount) * Math.PI * 2 + Math.random() * 0.2;
    const r = 1.44 + Math.random() * 0.22;
    sparkPos[i * 3] = Math.cos(a) * r;
    sparkPos[i * 3 + 1] = (Math.random() - 0.5) * 0.12;
    sparkPos[i * 3 + 2] = Math.sin(a) * r;
  }
  const sparkGeo = new THREE.BufferGeometry();
  sparkGeo.setAttribute("position", new THREE.BufferAttribute(sparkPos, 3));
  const sparkMat = new THREE.PointsMaterial({
    color: 0x62ffea,
    size: 0.042,
    transparent: true,
    opacity: 0.85,
    blending: THREE.AdditiveBlending,
    depthWrite: false
  });
  const ringSparkles = new THREE.Points(sparkGeo, sparkMat);
  orbitalPivot.add(ringSparkles);

  /* --------------------------------------------------------------------------
   * 3. SCULPTED MOLER BODY, HEAD, MUZZLE, GOGGLES & STRAP (Front/Side/Back)
   * -------------------------------------------------------------------------- */
  const characterGroup = new THREE.Group();
  characterGroup.name = "MolerCharacter";
  characterGroup.position.set(0, -0.34, 0);
  root.add(characterGroup);

  // Pear-shaped chubby torso emerging from the drive well (LatheGeometry)
  const torsoProfile = [
    new THREE.Vector2(0.0, 0.0),
    new THREE.Vector2(0.76, 0.0),
    new THREE.Vector2(0.79, 0.22),
    new THREE.Vector2(0.74, 0.52),
    new THREE.Vector2(0.66, 0.78),
    new THREE.Vector2(0.56, 0.94),
    new THREE.Vector2(0.0, 0.98)
  ];
  const torso = new THREE.Mesh(new THREE.LatheGeometry(torsoProfile, 64), furMat);
  torso.scale.set(1.0, 1.0, 0.94);
  characterGroup.add(torso);

  // Articulated Head Pivot
  const headPivot = new THREE.Group();
  headPivot.name = "HeadPivot";
  headPivot.position.set(0, 1.18, 0.02);
  characterGroup.add(headPivot);

  // Plump rounded head + subtle lower cheek fullness (exact silhouette from Front & Side)
  const cranium = new THREE.Mesh(new THREE.SphereGeometry(0.68, 48, 48), furMat);
  cranium.scale.set(1.06, 0.96, 1.0);
  headPivot.add(cranium);

  const cheekGeo = new THREE.SphereGeometry(0.36, 28, 28);
  const leftCheek = new THREE.Mesh(cheekGeo, furMat);
  leftCheek.position.set(-0.36, -0.18, 0.28);
  leftCheek.scale.set(1.05, 0.92, 0.95);
  const rightCheek = new THREE.Mesh(cheekGeo, furMat);
  rightCheek.position.set(0.36, -0.18, 0.28);
  rightCheek.scale.set(1.05, 0.92, 0.95);
  headPivot.add(leftCheek, rightCheek);

  // Projecting soft pale-beige muzzle (matches Side profile projection!)
  const muzzle = new THREE.Mesh(new THREE.SphereGeometry(0.33, 36, 36), muzzleMat);
  muzzle.scale.set(1.12, 0.84, 1.16);
  muzzle.position.set(0, -0.12, 0.52);
  headPivot.add(muzzle);

  // Glossy pink oval nose + two subtle nostrils
  const nose = new THREE.Mesh(new THREE.SphereGeometry(0.145, 28, 28), noseMat);
  nose.scale.set(1.18, 0.86, 0.85);
  nose.position.set(0, -0.05, 0.85);
  headPivot.add(nose);

  const nostrilMat = new THREE.MeshStandardMaterial({ color: 0x9c4654, roughness: 0.5 });
  const nostrilGeo = new THREE.SphereGeometry(0.025, 12, 12);
  const nL = new THREE.Mesh(nostrilGeo, nostrilMat);
  nL.position.set(-0.052, -0.06, 0.955);
  const nR = new THREE.Mesh(nostrilGeo, nostrilMat);
  nR.position.set(0.052, -0.06, 0.955);
  headPivot.add(nL, nR);

  // Happy open smiling mouth + pink tongue (visible in Front & Side views)
  const mouthCavity = new THREE.Mesh(
    new THREE.SphereGeometry(0.18, 24, 24),
    new THREE.MeshStandardMaterial({ color: 0x2d0d12, roughness: 0.7 })
  );
  mouthCavity.scale.set(1.18, 0.78, 0.55);
  mouthCavity.position.set(0, -0.27, 0.64);
  headPivot.add(mouthCavity);

  const tongue = new THREE.Mesh(
    new THREE.SphereGeometry(0.125, 20, 20),
    new THREE.MeshPhysicalMaterial({ color: 0xe86c7d, roughness: 0.32, clearcoat: 0.6 })
  );
  tongue.scale.set(1.1, 0.48, 0.75);
  tongue.position.set(0, -0.32, 0.69);
  headPivot.add(tongue);

  // Cute round ears with rosy pink inner bowls (positioned accurately on upper-sides)
  function createEar(side) {
    const ear = new THREE.Group();
    const outer = new THREE.Mesh(new THREE.SphereGeometry(0.17, 24, 24), furMat);
    outer.scale.set(0.65, 1.0, 0.82);
    ear.add(outer);

    const inner = new THREE.Mesh(new THREE.SphereGeometry(0.11, 20, 20), skinPinkMat);
    inner.scale.set(0.5, 0.85, 0.6);
    inner.position.set(side * 0.035, -0.01, 0.055);
    ear.add(inner);

    ear.position.set(side * 0.64, 0.30, -0.08);
    ear.rotation.z = -side * 0.24;
    ear.rotation.y = side * 0.28;
    return ear;
  }
  headPivot.add(createEar(-1), createEar(1));

  // Glossy dark expressive eyes with crisp studio catchlights
  const eyeGroup = new THREE.Group();
  headPivot.add(eyeGroup);

  const eyeBlackMat = new THREE.MeshPhysicalMaterial({
    color: 0x06080c,
    roughness: 0.04,
    metalness: 0.05,
    clearcoat: 1.0,
    clearcoatRoughness: 0.04
  });
  const catchlightMat = new THREE.MeshBasicMaterial({ color: 0xffffff });

  const eyes = [];
  for (const side of [-1, 1]) {
    const socket = new THREE.Group();
    socket.position.set(side * 0.30, 0.09, 0.56);

    const eyeball = new THREE.Mesh(new THREE.SphereGeometry(0.092, 24, 24), eyeBlackMat);
    socket.add(eyeball);

    const glintMain = new THREE.Mesh(new THREE.SphereGeometry(0.028, 12, 12), catchlightMat);
    glintMain.position.set(side * 0.02 + 0.025, 0.032, 0.078);
    socket.add(glintMain);

    const glintSub = new THREE.Mesh(new THREE.SphereGeometry(0.013, 10, 10), catchlightMat);
    glintSub.position.set(-0.024, -0.026, 0.082);
    socket.add(glintSub);

    eyeGroup.add(socket);
    eyes.push(socket);
  }

  // Delicate translucent whiskers (3 per cheek)
  const whiskerMat = new THREE.MeshBasicMaterial({ color: 0x8e7c74, transparent: true, opacity: 0.55 });
  for (const side of [-1, 1]) {
    for (let w = -1; w <= 1; w++) {
      const curve = new THREE.QuadraticBezierCurve3(
        new THREE.Vector3(side * 0.28, -0.10 + w * 0.045, 0.68),
        new THREE.Vector3(side * 0.50, -0.11 + w * 0.06, 0.66),
        new THREE.Vector3(side * 0.68, -0.14 + w * 0.085, 0.56)
      );
      const whisker = new THREE.Mesh(new THREE.TubeGeometry(curve, 10, 0.0055, 6, false), whiskerMat);
      headPivot.add(whisker);
    }
  }

  /* --------------------------------------------------------------------------
   * 4. WRAP-AROUND CYAN SKI GOGGLES + CONTOURED REAR STRAP (Front/Side/Back)
   * -------------------------------------------------------------------------- */
  const goggleAssembly = new THREE.Group();
  goggleAssembly.name = "CyanGoggles";
  goggleAssembly.position.set(0, 0.44, 0.30);
  goggleAssembly.rotation.x = -0.46; // Perched authentically on forehead matching turnaround
  headPivot.add(goggleAssembly);

  // Sculpted wrap-around goggle outer frame (rounded ski-goggle contour with nose bridge arch)
  const goggleShape = new THREE.Shape();
  goggleShape.moveTo(-0.44, 0.18);
  goggleShape.quadraticCurveTo(0, 0.25, 0.44, 0.18);
  goggleShape.quadraticCurveTo(0.55, 0.14, 0.53, -0.02);
  goggleShape.quadraticCurveTo(0.50, -0.18, 0.30, -0.19);
  goggleShape.quadraticCurveTo(0.14, -0.19, 0.08, -0.09);
  goggleShape.quadraticCurveTo(0, -0.04, -0.08, -0.09);
  goggleShape.quadraticCurveTo(-0.14, -0.19, -0.30, -0.19);
  goggleShape.quadraticCurveTo(-0.50, -0.18, -0.53, -0.02);
  goggleShape.quadraticCurveTo(-0.55, 0.14, -0.44, 0.18);

  const visorHole = new THREE.Path();
  visorHole.moveTo(-0.37, 0.12);
  visorHole.quadraticCurveTo(0, 0.18, 0.37, 0.12);
  visorHole.quadraticCurveTo(0.45, 0.09, 0.44, -0.02);
  visorHole.quadraticCurveTo(0.42, -0.12, 0.27, -0.13);
  visorHole.quadraticCurveTo(0.15, -0.13, 0.09, -0.05);
  visorHole.quadraticCurveTo(0, -0.01, -0.09, -0.05);
  visorHole.quadraticCurveTo(-0.15, -0.13, -0.27, -0.13);
  visorHole.quadraticCurveTo(-0.42, -0.12, -0.44, -0.02);
  visorHole.quadraticCurveTo(-0.45, 0.09, -0.37, 0.12);
  goggleShape.holes.push(visorHole);

  const goggleFrameGeo = new THREE.ExtrudeGeometry(goggleShape, {
    depth: 0.16,
    bevelEnabled: true,
    bevelThickness: 0.032,
    bevelSize: 0.026,
    bevelSegments: 6,
    curveSegments: 24
  });
  goggleFrameGeo.center();
  // Gently bend vertices around head curvature
  const posAttr = goggleFrameGeo.attributes.position;
  for (let i = 0; i < posAttr.count; i++) {
    const x = posAttr.getX(i);
    const z = posAttr.getZ(i);
    posAttr.setZ(i, z - x * x * 0.42);
  }
  goggleFrameGeo.computeVertexNormals();

  const goggleFrame = new THREE.Mesh(goggleFrameGeo, goggleFrameMat);
  goggleAssembly.add(goggleFrame);

  // Curved crystal-clear cyan acrylic visor plate inset inside goggle frame
  const lensShape = new THREE.Shape(visorHole.getPoints(32));
  const lensGeo = new THREE.ExtrudeGeometry(lensShape, { depth: 0.03, bevelEnabled: false });
  lensGeo.center();
  const lPos = lensGeo.attributes.position;
  for (let i = 0; i < lPos.count; i++) {
    const x = lPos.getX(i);
    const z = lPos.getZ(i);
    lPos.setZ(i, z - x * x * 0.42 + 0.055);
  }
  lensGeo.computeVertexNormals();
  const goggleVisor = new THREE.Mesh(lensGeo, goggleLensMat);
  goggleAssembly.add(goggleVisor);

  // Side temple buckle clips (clearly seen in Side profile!)
  for (const side of [-1, 1]) {
    const buckle = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.15, 0.11), goggleFrameMat);
    buckle.position.set(side * 0.53, -0.01, -0.11);
    buckle.rotation.y = side * 0.42;
    goggleAssembly.add(buckle);
  }

  // Contoured Matte-Charcoal Elastic Head Strap wrapping around the BACK of the head
  // (matches both Side and Back turnaround views cleanly!)
  const strapPoints = [];
  const strapSegs = 40;
  for (let i = 0; i <= strapSegs; i++) {
    // Arc from left temple (angle ~0.18 rad) around the back (PI) to right temple
    const t = i / strapSegs;
    const angle = -0.18 + t * (Math.PI + 0.36);
    const x = Math.cos(angle) * 0.705;
    const z = -Math.sin(angle) * 0.695 + 0.06;
    const y = 0.24 - Math.sin(angle) * 0.24; // Gently dips lower around the occiput like turnaround!
    strapPoints.push(new THREE.Vector3(x, y, z));
  }
  const strapCurve = new THREE.CatmullRomCurve3(strapPoints);
  const strapGeo = new THREE.TubeGeometry(strapCurve, 48, 0.068, 12, false);
  // Flatten tube slightly into a band profile
  strapGeo.scale(1.0, 1.25, 1.0);
  const strapMesh = new THREE.Mesh(strapGeo, strapMat);
  headPivot.add(strapMesh);

  /* --------------------------------------------------------------------------
   * 5. ARMS, 5-FINGERED PAWS & SCULPTED FAN-SHAPED GLOWING MINT BRUSH
   * -------------------------------------------------------------------------- */
  const brushPivot = new THREE.Group();
  brushPivot.name = "BrushPivot";
  brushPivot.position.set(0.12, 0.52, 0.66);
  brushPivot.rotation.set(0.06, 0.08, -0.74); // Exact diagonal sweep angle from turnaround
  characterGroup.add(brushPivot);

  // Translucent cyan handle rod with rounded end-caps
  const handle = new THREE.Mesh(new THREE.CapsuleGeometry(0.044, 1.16, 12, 24), brushHandleMat);
  brushPivot.add(handle);

  // Sculpted bell/fan ferrule at top of broom
  const ferruleShape = new THREE.Shape();
  ferruleShape.moveTo(-0.065, 0);
  ferruleShape.quadraticCurveTo(-0.07, 0.14, -0.22, 0.24);
  ferruleShape.lineTo(0.22, 0.24);
  ferruleShape.quadraticCurveTo(0.07, 0.14, 0.065, 0);
  ferruleShape.closePath();

  const ferruleGeo = new THREE.ExtrudeGeometry(ferruleShape, {
    depth: 0.09,
    bevelEnabled: true,
    bevelThickness: 0.025,
    bevelSize: 0.022,
    bevelSegments: 5
  });
  ferruleGeo.center();
  const ferrule = new THREE.Mesh(ferruleGeo, brushHandleMat);
  ferrule.position.set(0, 0.68, 0);
  brushPivot.add(ferrule);

  // 42 sculpted fanning luminous mint bristle strands (multi-row soft plush fan!)
  const bristleGroup = new THREE.Group();
  bristleGroup.position.set(0, 0.78, 0);
  brushPivot.add(bristleGroup);

  const strandGeo = new THREE.CylinderGeometry(0.009, 0.014, 0.42, 8);
  const strands = new THREE.InstancedMesh(strandGeo, bristleMat, 42);
  const sDummy = new THREE.Object3D();
  let sIdx = 0;
  for (let row = -1; row <= 1; row++) {
    const countInRow = 14;
    for (let j = 0; j < countInRow; j++) {
      const frac = j / (countInRow - 1) - 0.5;
      const spreadAngle = frac * 0.56;
      const x = frac * 0.42;
      const z = row * 0.032;
      const lenScale = 1.0 - Math.abs(frac) * 0.14;
      sDummy.position.set(x + Math.sin(spreadAngle) * 0.16, 0.18 * lenScale, z);
      sDummy.rotation.set(row * 0.06, 0, -spreadAngle);
      sDummy.scale.set(1, lenScale, 1);
      sDummy.updateMatrix();
      strands.setMatrixAt(sIdx++, sDummy.matrix);
    }
  }
  strands.instanceMatrix.needsUpdate = true;
  bristleGroup.add(strands);

  // Soft glowing point light right inside the mint brush head so it casts real mint light on Moler's face!
  const brushGlow = new THREE.PointLight(0x4bfce4, 3.2, 3.8);
  brushGlow.position.set(0, 0.96, 0.15);
  brushPivot.add(brushGlow);

  // Fuzzy Arms + Cute Pink Paws gripping the broomstick diagonally
  function addArmAndPaw(shoulderPos, pawPos, rot) {
    const armCurve = new THREE.QuadraticBezierCurve3(
      shoulderPos,
      new THREE.Vector3((shoulderPos.x + pawPos.x) * 0.58, (shoulderPos.y + pawPos.y) * 0.48, (shoulderPos.z + pawPos.z) * 0.65),
      pawPos
    );
    const arm = new THREE.Mesh(new THREE.TubeGeometry(armCurve, 18, 0.16, 16, false), furMat);
    characterGroup.add(arm);

    const paw = new THREE.Group();
    paw.position.copy(pawPos);
    paw.rotation.copy(rot);
    const palm = new THREE.Mesh(new THREE.SphereGeometry(0.125, 20, 20), skinPinkMat);
    palm.scale.set(1.05, 0.78, 1.12);
    paw.add(palm);

    // 4 cute little rounded fingers curled around handle
    const fGeo = new THREE.CapsuleGeometry(0.028, 0.065, 6, 10);
    for (let f = -1.5; f <= 1.5; f += 1) {
      const finger = new THREE.Mesh(fGeo, skinPinkMat);
      finger.position.set(f * 0.044, 0.01, 0.10);
      finger.rotation.x = Math.PI * 0.42;
      paw.add(finger);
    }
    characterGroup.add(paw);
  }

  // Left arm (lower grip) & Right arm (upper grip near brush) matching Front & Side views
  addArmAndPaw(
    new THREE.Vector3(-0.62, 0.56, 0.22),
    new THREE.Vector3(-0.14, 0.34, 0.68),
    new THREE.Euler(0.2, 0.3, -0.6)
  );
  addArmAndPaw(
    new THREE.Vector3(0.62, 0.62, 0.20),
    new THREE.Vector3(0.38, 0.70, 0.66),
    new THREE.Euler(0.1, -0.35, -0.8)
  );

  root.userData.sculptRuntime = {
    characterGroup,
    headPivot,
    orbitalPivot,
    ringSparkles,
    brushPivot,
    eyes
  };

  return root;
}
