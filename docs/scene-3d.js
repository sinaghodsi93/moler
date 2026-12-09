import * as THREE from "https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js";

const REDUCED_MOTION = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

function supportsWebGL() {
  try {
    const c = document.createElement("canvas");
    return !!(window.WebGLRenderingContext && (c.getContext("webgl2") || c.getContext("webgl")));
  } catch {
    return false;
  }
}

/* ============================================================================
 * STAGE 1: Interactive 3D Moler Sculpture + Live Cache Sweep Field (Hero)
 * ============================================================================ */
function initHeroScene() {
  const container = document.getElementById("hero-stage");
  const canvas = document.getElementById("hero-canvas");
  const fallback = document.getElementById("hero-fallback");
  const triggerBtn = document.getElementById("sweep-trigger");
  const statusText = document.getElementById("sweep-status");
  const statusDot = document.getElementById("sweep-dot");

  if (!container || !canvas) return;

  if (!supportsWebGL() || REDUCED_MOTION) {
    canvas.hidden = true;
    if (fallback) fallback.hidden = false;
    if (triggerBtn) triggerBtn.hidden = true;
    if (statusText) statusText.textContent = "Moler 3D hardware studio preview";
    return;
  }

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: "high-performance" });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.18;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(36, 1, 0.1, 100);
  camera.position.set(0, 1.35, 6.4);
  camera.lookAt(0, 0.1, 0);

  // Studio Three-Point + Bioluminescent Rim Lighting
  scene.add(new THREE.AmbientLight(0x9ec5e8, 0.65));

  const keyLight = new THREE.DirectionalLight(0xffffff, 2.0);
  keyLight.position.set(4.5, 6.2, 5.2);
  scene.add(keyLight);

  const mintRim = new THREE.PointLight(0x22e5c7, 7.5, 16);
  mintRim.position.set(2.8, 2.4, 2.5);
  scene.add(mintRim);

  const cyanFill = new THREE.PointLight(0x29b8fa, 5.2, 16);
  cyanFill.position.set(-3.4, -0.8, 3.0);
  scene.add(cyanFill);

  const coralAccent = new THREE.PointLight(0xfa6b70, 2.2, 10);
  coralAccent.position.set(-1.6, 2.8, -2.6);
  scene.add(coralAccent);

  // Root Assembly (smoothly tracks pointer)
  const rig = new THREE.Group();
  rig.position.y = 0.18;
  scene.add(rig);

  // 1. Anodized Aluminum Mac Drive Portal Base
  const metalMat = new THREE.MeshPhysicalMaterial({
    color: 0x8ea3b8,
    metalness: 0.88,
    roughness: 0.24,
    clearcoat: 0.6,
    clearcoatRoughness: 0.2
  });

  const darkCoreMat = new THREE.MeshStandardMaterial({
    color: 0x0b1220,
    metalness: 0.7,
    roughness: 0.42
  });

  const baseRing = new THREE.Mesh(new THREE.TorusGeometry(1.18, 0.16, 28, 84), metalMat);
  baseRing.rotation.x = Math.PI / 2;
  baseRing.position.y = -0.62;
  rig.add(baseRing);

  const baseCyl = new THREE.Mesh(new THREE.CylinderGeometry(1.18, 1.26, 0.34, 64, 1, true), metalMat);
  baseCyl.position.y = -0.78;
  rig.add(baseCyl);

  const innerWell = new THREE.Mesh(new THREE.CylinderGeometry(1.06, 1.06, 0.3, 48), darkCoreMat);
  innerWell.position.y = -0.76;
  rig.add(innerWell);

  // 2. Sculpted Tilted Frosted-Glass Orbital Storage Ring
  const glassRingMat = new THREE.MeshPhysicalMaterial({
    color: 0x9ef5ea,
    metalness: 0.12,
    roughness: 0.14,
    transmission: 0.72,
    transparent: true,
    opacity: 0.78,
    ior: 1.45,
    thickness: 0.5,
    clearcoat: 1.0
  });

  const orbitalGroup = new THREE.Group();
  orbitalGroup.rotation.z = 0.36;
  orbitalGroup.rotation.x = 0.24;
  rig.add(orbitalGroup);

  const orbitalTorus = new THREE.Mesh(new THREE.TorusGeometry(1.88, 0.11, 32, 110), glassRingMat);
  orbitalTorus.rotation.x = Math.PI / 2;
  orbitalGroup.add(orbitalTorus);

  // Glowing Mint Edge Filament inside orbital ring
  const glowFilamentMat = new THREE.MeshBasicMaterial({
    color: 0x22e5c7,
    transparent: true,
    opacity: 0.65
  });
  const glowFilament = new THREE.Mesh(new THREE.TorusGeometry(1.88, 0.02, 16, 110), glowFilamentMat);
  glowFilament.rotation.x = Math.PI / 2;
  orbitalGroup.add(glowFilament);

  // 3. Procedural 3D Moler Character emerging from the drive ring
  const moleGroup = new THREE.Group();
  moleGroup.position.y = -0.05;
  rig.add(moleGroup);

  const furMat = new THREE.MeshPhysicalMaterial({
    color: 0x3b2c27,
    roughness: 0.78,
    metalness: 0.04,
    sheen: 0.85,
    sheenRoughness: 0.6,
    sheenColor: new THREE.Color(0x6c544b)
  });

  const snoutMat = new THREE.MeshStandardMaterial({
    color: 0x70584f,
    roughness: 0.72
  });

  const noseMat = new THREE.MeshPhysicalMaterial({
    color: 0xfa7c85,
    roughness: 0.28,
    clearcoat: 0.9
  });

  const goggleFrameMat = new THREE.MeshPhysicalMaterial({
    color: 0xd6eef5,
    metalness: 0.72,
    roughness: 0.18,
    clearcoat: 0.9
  });

  const goggleLensMat = new THREE.MeshPhysicalMaterial({
    color: 0x22e5c7,
    emissive: 0x0f7d72,
    emissiveIntensity: 0.65,
    metalness: 0.15,
    roughness: 0.08,
    transparent: true,
    opacity: 0.86,
    clearcoat: 1.0
  });

  // Torso + Head
  const torso = new THREE.Mesh(new THREE.CapsuleGeometry(0.68, 0.56, 20, 32), furMat);
  torso.position.y = -0.22;
  moleGroup.add(torso);

  const headPivot = new THREE.Group();
  headPivot.position.set(0, 0.38, 0);
  moleGroup.add(headPivot);

  const head = new THREE.Mesh(new THREE.SphereGeometry(0.66, 36, 36), furMat);
  head.scale.set(1.04, 0.96, 1.0);
  headPivot.add(head);

  // Cute round ears
  const earGeo = new THREE.SphereGeometry(0.21, 24, 24);
  const leftEar = new THREE.Mesh(earGeo, furMat);
  leftEar.position.set(-0.48, 0.44, -0.06);
  const rightEar = new THREE.Mesh(earGeo, furMat);
  rightEar.position.set(0.48, 0.44, -0.06);
  headPivot.add(leftEar, rightEar);

  // Snout + Rosy Pink Nose
  const snout = new THREE.Mesh(new THREE.SphereGeometry(0.26, 24, 24), snoutMat);
  snout.scale.set(1.15, 0.82, 0.9);
  snout.position.set(0, -0.08, 0.54);
  headPivot.add(snout);

  const nose = new THREE.Mesh(new THREE.SphereGeometry(0.115, 20, 20), noseMat);
  nose.scale.set(1.18, 0.88, 0.9);
  nose.position.set(0, -0.03, 0.75);
  headPivot.add(nose);

  // Signature Translucent Cyan Goggles (sitting slightly tilted on Moler's brow/eyes)
  const goggleGroup = new THREE.Group();
  goggleGroup.position.set(0, 0.16, 0.52);
  goggleGroup.rotation.x = -0.14;
  headPivot.add(goggleGroup);

  const lensRingGeo = new THREE.TorusGeometry(0.21, 0.042, 18, 40);
  const lensDiscGeo = new THREE.CircleGeometry(0.19, 32);

  const leftRim = new THREE.Mesh(lensRingGeo, goggleFrameMat);
  leftRim.position.set(-0.23, 0, 0);
  const leftLens = new THREE.Mesh(lensDiscGeo, goggleLensMat);
  leftLens.position.set(-0.23, 0, 0.01);

  const rightRim = new THREE.Mesh(lensRingGeo, goggleFrameMat);
  rightRim.position.set(0.23, 0, 0);
  const rightLens = new THREE.Mesh(lensDiscGeo, goggleLensMat);
  rightLens.position.set(0.23, 0, 0.01);

  const bridge = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.055, 0.055), goggleFrameMat);
  goggleGroup.add(leftRim, leftLens, rightRim, rightLens, bridge);

  // Glossy Dark Pupils behind goggles
  const pupilMat = new THREE.MeshStandardMaterial({ color: 0x050911, roughness: 0.1, metalness: 0.2 });
  const pupilGeo = new THREE.SphereGeometry(0.068, 16, 16);
  const leftPupil = new THREE.Mesh(pupilGeo, pupilMat);
  leftPupil.position.set(-0.22, 0.0, 0.03);
  const rightPupil = new THREE.Mesh(pupilGeo, pupilMat);
  rightPupil.position.set(0.22, 0.0, 0.03);
  goggleGroup.add(leftPupil, rightPupil);

  // Tiny Paws resting on anodized rim
  const pawGeo = new THREE.SphereGeometry(0.17, 20, 20);
  const leftPaw = new THREE.Mesh(pawGeo, noseMat);
  leftPaw.scale.set(1.1, 0.72, 1.25);
  leftPaw.position.set(-0.52, -0.52, 0.86);
  const rightPaw = new THREE.Mesh(pawGeo, noseMat);
  rightPaw.scale.set(1.1, 0.72, 1.25);
  rightPaw.position.set(0.52, -0.52, 0.86);
  moleGroup.add(leftPaw, rightPaw);

  // Bioluminescent Mint Sweeper Wand orbiting smoothly along the ring
  const wandGroup = new THREE.Group();
  rig.add(wandGroup);
  const wandHandle = new THREE.Mesh(
    new THREE.CylinderGeometry(0.035, 0.045, 1.05, 16),
    goggleFrameMat
  );
  wandHandle.position.set(1.38, 0.15, 0.55);
  wandHandle.rotation.z = -0.52;
  wandGroup.add(wandHandle);

  const brushHead = new THREE.Mesh(
    new THREE.ConeGeometry(0.24, 0.38, 24),
    new THREE.MeshBasicMaterial({ color: 0x3ef7dc, transparent: true, opacity: 0.9 })
  );
  brushHead.position.set(1.68, 0.62, 0.55);
  brushHead.rotation.z = -0.52;
  wandGroup.add(brushHead);

  // Expanding Scanner Shockwave Ring (visible during interactive sweep)
  const waveMat = new THREE.MeshBasicMaterial({
    color: 0x22e5c7,
    transparent: true,
    opacity: 0.0,
    side: THREE.DoubleSide
  });
  const sweepWave = new THREE.Mesh(new THREE.RingGeometry(0.95, 1.15, 72), waveMat);
  sweepWave.rotation.x = Math.PI / 2;
  sweepWave.position.y = -0.45;
  rig.add(sweepWave);

  // 4. 420 Orbiting Crystalline "Cache Clutter" Particles (InstancedMesh = 1 single draw call!)
  const COUNT = 420;
  const shardGeo = new THREE.OctahedronGeometry(0.065, 0);
  const shardMat = new THREE.MeshStandardMaterial({
    roughness: 0.25,
    metalness: 0.35,
    emissive: 0x102832,
    emissiveIntensity: 0.4
  });
  const shards = new THREE.InstancedMesh(shardGeo, shardMat, COUNT);
  rig.add(shards);

  const clutterPalette = [
    new THREE.Color(0xfa6b70), // coral clutter
    new THREE.Color(0xffb33d), // amber logs
    new THREE.Color(0x29b8fa), // cyan caches
    new THREE.Color(0x8f94ff), // indigo builds
    new THREE.Color(0x22e5c7)  // mint sparkle
  ];

  const particleData = [];
  const dummy = new THREE.Object3D();

  for (let i = 0; i < COUNT; i++) {
    const angle = Math.random() * Math.PI * 2;
    const radius = 1.65 + Math.random() * 1.95;
    const yOffset = (Math.random() - 0.5) * 1.6;
    const speed = 0.16 + Math.random() * 0.34;
    const scale = 0.42 + Math.random() * 1.05;

    particleData.push({
      angle,
      baseRadius: radius,
      radius,
      yOffset,
      speed,
      scale,
      spin: (Math.random() - 0.5) * 2.2,
      sweptDelay: Math.random() * 0.45
    });

    shards.setColorAt(i, clutterPalette[i % clutterPalette.length]);
  }
  if (shards.instanceColor) shards.instanceColor.needsUpdate = true;

  // Sweep State Machine
  let isCleaned = false;
  let sweepProgress = 0; // 0 = cluttered, 1 = clean
  let sweepTarget = 0;
  let waveAnim = 0;

  function updateHUD() {
    if (!statusText || !statusDot || !triggerBtn) return;
    if (sweepTarget === 1) {
      statusDot.classList.add("is-clean");
      statusText.textContent = "0 B clutter — Mac drive swept clean";
      triggerBtn.textContent = "Scatter clutter";
    } else {
      statusDot.classList.remove("is-clean");
      statusText.textContent = "9.61 GB cache clutter orbiting";
      triggerBtn.textContent = "Sweep cache in 3D";
    }
  }

  if (triggerBtn) {
    triggerBtn.addEventListener("click", () => {
      isCleaned = !isCleaned;
      sweepTarget = isCleaned ? 1 : 0;
      if (isCleaned) waveAnim = 0.001;
      updateHUD();
    });
  }

  // Smooth Pointer Tracking
  const pointer = { x: 0, y: 0, targetX: 0, targetY: 0 };
  container.addEventListener("pointermove", (e) => {
    const rect = container.getBoundingClientRect();
    pointer.targetX = ((e.clientX - rect.left) / rect.width) * 2 - 1;
    pointer.targetY = -(((e.clientY - rect.top) / rect.height) * 2 - 1);
  });
  container.addEventListener("pointerleave", () => {
    pointer.targetX = 0;
    pointer.targetY = 0;
  });

  function resize() {
    const w = container.clientWidth;
    const h = container.clientHeight;
    if (w <= 0 || h <= 0) return;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
  }
  resize();
  new ResizeObserver(resize).observe(container);

  // Zero-waste lifecycle: pause loop whenever scrolled offscreen or tab hidden
  let visible = true;
  let rafId = 0;
  const clock = new THREE.Clock();

  const io = new IntersectionObserver(
    (entries) => {
      visible = entries[0]?.isIntersecting ?? true;
      if (visible && !document.hidden && !rafId) {
        clock.getDelta();
        rafId = requestAnimationFrame(animate);
      }
    },
    { threshold: 0.05 }
  );
  io.observe(container);

  document.addEventListener("visibilitychange", () => {
    if (!document.hidden && visible && !rafId) {
      clock.getDelta();
      rafId = requestAnimationFrame(animate);
    }
  });

  function animate() {
    if (!visible || document.hidden) {
      rafId = 0;
      return;
    }
    rafId = requestAnimationFrame(animate);

    const dt = Math.min(clock.getDelta(), 0.05);
    const t = clock.elapsedTime;

    pointer.x += (pointer.targetX - pointer.x) * 0.08;
    pointer.y += (pointer.targetY - pointer.y) * 0.08;

    // Smooth sweep state interpolation
    sweepProgress += (sweepTarget - sweepProgress) * Math.min(1, dt * 2.4);

    // Subtle organic floating + pointer-driven tilt
    rig.rotation.y = pointer.x * 0.34 + Math.sin(t * 0.45) * 0.08;
    rig.rotation.x = -pointer.y * 0.16;

    // Head tracks cursor like a curious little mole
    headPivot.rotation.y = pointer.x * 0.42;
    headPivot.rotation.x = -pointer.y * 0.24;
    moleGroup.position.y = -0.05 + Math.sin(t * 1.6) * 0.04;

    // Spin orbital storage ring & wand faster while sweeping
    const spinBoost = 1 + Math.abs(sweepTarget - sweepProgress) * 5.0;
    orbitalGroup.rotation.y += dt * 0.35 * spinBoost;
    wandGroup.rotation.y = Math.sin(t * 1.1) * 0.55 + sweepProgress * Math.PI * 2;

    // Scanner shockwave animation
    if (waveAnim > 0) {
      waveAnim += dt * 1.35;
      const s = 1 + waveAnim * 3.8;
      sweepWave.scale.set(s, s, 1);
      waveMat.opacity = Math.max(0, 0.78 * (1 - waveAnim));
      if (waveAnim >= 1) {
        waveAnim = 0;
        waveMat.opacity = 0;
      }
    }

    // Update all 420 cache shards in a single instanced batch
    for (let i = 0; i < COUNT; i++) {
      const p = particleData[i];
      p.angle += dt * p.speed * (1 + sweepProgress * 2.6);

      const localSweep = Math.max(0, Math.min(1, (sweepProgress - p.sweptDelay * 0.5) / 0.65));
      const radius = p.baseRadius * (1 - localSweep * 0.58) + localSweep * 0.35;
      const y = p.yOffset * (1 - localSweep * 0.85) + Math.sin(t * 1.2 + i) * 0.07;

      // Shrink clutter shards into quiet tiny emerald stardust once swept
      const curScale = p.scale * (1 - localSweep * 0.88);

      dummy.position.set(Math.cos(p.angle) * radius, y, Math.sin(p.angle) * radius);
      dummy.rotation.set(t * p.spin, p.angle, t * 0.6);
      dummy.scale.setScalar(Math.max(0.06, curScale));
      dummy.updateMatrix();
      shards.setMatrixAt(i, dummy.matrix);
    }
    shards.instanceMatrix.needsUpdate = true;

    renderer.render(scene, camera);
  }

  rafId = requestAnimationFrame(animate);
}

/* ============================================================================
 * STAGE 2: Interactive 3D Space Lens Isometric Treemap
 * ============================================================================ */
function initSpaceLensScene() {
  const container = document.getElementById("spacelens-stage");
  const canvas = document.getElementById("spacelens-canvas");
  const nameEl = document.getElementById("treemap-name");
  const pathEl = document.getElementById("treemap-path");
  const sizeEl = document.getElementById("treemap-size");
  const swatchEl = document.getElementById("treemap-swatch");

  if (!container || !canvas || !supportsWebGL()) return;

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.15;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(34, 1, 0.1, 60);
  camera.position.set(4.8, 4.9, 5.4);
  camera.lookAt(0, 0.15, 0);

  scene.add(new THREE.AmbientLight(0xaad2f0, 0.72));
  const dir = new THREE.DirectionalLight(0xffffff, 1.9);
  dir.position.set(5, 8, 4);
  scene.add(dir);

  const rim = new THREE.PointLight(0x22e5c7, 5, 16);
  rim.position.set(-4, 3, -3);
  scene.add(rim);

  const board = new THREE.Group();
  scene.add(board);

  // Dark anodized platter beneath treemap tiles
  const platter = new THREE.Mesh(
    new THREE.BoxGeometry(4.5, 0.16, 3.3),
    new THREE.MeshPhysicalMaterial({ color: 0x0d1626, metalness: 0.78, roughness: 0.3, clearcoat: 0.4 })
  );
  platter.position.y = -0.1;
  board.add(platter);

  // Proportional 3D Space Lens folder slabs
  const FOLDERS = [
    { name: "Applications", path: "/Applications", size: "38.4 GB", x: -1.12, z: -0.58, w: 1.95, d: 1.75, h: 1.18, color: 0x22e5c7, hex: "#22e5c7" },
    { name: "Developer", path: "~/Library/Developer", size: "24.1 GB", x: 0.92, z: -0.78, w: 1.88, d: 1.35, h: 0.88, color: 0x29b8fa, hex: "#29b8fa" },
    { name: "Downloads", path: "~/Downloads", size: "11.8 GB", x: -1.38, z: 0.92, w: 1.44, d: 1.0, h: 0.62, color: 0xfa6b70, hex: "#fa6b70" },
    { name: "System Caches", path: "~/Library/Caches", size: "9.6 GB", x: 0.02, z: 0.92, w: 1.16, d: 1.0, h: 0.54, color: 0xffb33d, hex: "#ffb33d" },
    { name: "Docker & Builds", path: "~/Projects/node_modules", size: "6.2 GB", x: 1.28, z: 0.35, w: 1.16, d: 0.72, h: 0.44, color: 0x8f94ff, hex: "#8f94ff" },
    { name: "Mail & Archives", path: "~/Library/Mail", size: "4.4 GB", x: 1.28, z: 1.12, w: 1.16, d: 0.62, h: 0.34, color: 0x33d997, hex: "#33d997" }
  ];

  const blocks = [];
  for (const item of FOLDERS) {
    const mat = new THREE.MeshPhysicalMaterial({
      color: item.color,
      emissive: item.color,
      emissiveIntensity: 0.14,
      metalness: 0.18,
      roughness: 0.22,
      clearcoat: 0.95,
      transparent: true,
      opacity: 0.9
    });
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(item.w, item.h, item.d), mat);
    mesh.position.set(item.x, item.h * 0.5, item.z);
    mesh.userData = { item, baseY: item.h * 0.5, targetLift: 0 };
    board.add(mesh);
    blocks.push(mesh);
  }

  const raycaster = new THREE.Raycaster();
  const mouse = new THREE.Vector2(-9, -9);
  let activeMesh = blocks[0];

  function showInfo(item) {
    if (nameEl) nameEl.textContent = item.name;
    if (pathEl) pathEl.textContent = item.path;
    if (sizeEl) sizeEl.textContent = item.size;
    if (swatchEl) swatchEl.style.background = item.hex;
  }
  showInfo(FOLDERS[0]);

  function handlePointer(e) {
    const rect = canvas.getBoundingClientRect();
    mouse.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
    mouse.y = -(((e.clientY - rect.top) / rect.height) * 2 - 1);

    raycaster.setFromCamera(mouse, camera);
    const hits = raycaster.intersectObjects(blocks, false);
    if (hits.length > 0 && hits[0].object !== activeMesh) {
      activeMesh = hits[0].object;
      showInfo(activeMesh.userData.item);
    }
  }

  canvas.addEventListener("pointermove", handlePointer);
  canvas.addEventListener("click", handlePointer);

  function resize() {
    const w = canvas.clientWidth;
    const h = canvas.clientHeight;
    if (w <= 0 || h <= 0) return;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
  }
  resize();
  new ResizeObserver(resize).observe(canvas);

  let visible = false;
  let rafId = 0;
  const clock = new THREE.Clock();

  const io = new IntersectionObserver(
    (entries) => {
      visible = entries[0]?.isIntersecting ?? false;
      if (visible && !document.hidden && !rafId) {
        clock.getDelta();
        rafId = requestAnimationFrame(animate);
      }
    },
    { threshold: 0.05 }
  );
  io.observe(container);

  function animate() {
    if (!visible || document.hidden) {
      rafId = 0;
      return;
    }
    rafId = requestAnimationFrame(animate);

    const t = clock.elapsedTime;
    board.rotation.y = Math.sin(t * 0.25) * 0.14;

    for (const mesh of blocks) {
      const isSelected = mesh === activeMesh;
      const targetY = mesh.userData.baseY + (isSelected ? 0.34 : 0);
      mesh.position.y += (targetY - mesh.position.y) * 0.14;
      const targetEmissive = isSelected ? 0.42 : 0.12;
      mesh.material.emissiveIntensity += (targetEmissive - mesh.material.emissiveIntensity) * 0.14;
    }

    renderer.render(scene, camera);
  }
}

initHeroScene();
initSpaceLensScene();
