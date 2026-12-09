import * as THREE from "https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js";
import { RoomEnvironment } from "https://cdn.jsdelivr.net/npm/three@0.170.0/examples/jsm/environments/RoomEnvironment.js";
import { createMolerSculpt } from "./moler-model.js";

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
 * STAGE 1: Studio PBR 3D Moler Sculpture (Turnaround Rebuild) + Interactive Sweep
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
    if (statusText) statusText.textContent = "Moler 3D studio render";
    return;
  }

  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: "high-performance" });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.12;

  const scene = new THREE.Scene();

  // Real Studio Softbox Reflections via PMREM RoomEnvironment (makes aluminum, glass & goggles gleam!)
  const pmrem = new THREE.PMREMGenerator(renderer);
  const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environment = envTex;
  scene.environmentIntensity = 0.68;

  const camera = new THREE.PerspectiveCamera(34, 1, 0.1, 100);
  camera.position.set(0, 0.85, 6.4);
  camera.lookAt(0, 0.08, 0);

  // Calibrated Studio Key / Rim / Cool Fill Lighting
  scene.add(new THREE.HemisphereLight(0xdaf0ff, 0x162238, 0.65));

  const keyLight = new THREE.DirectionalLight(0xfffaf2, 2.2);
  keyLight.position.set(4.0, 5.5, 5.2);
  scene.add(keyLight);

  const rimMint = new THREE.SpotLight(0x3af7dc, 12, 16, Math.PI * 0.38, 0.65);
  rimMint.position.set(3.2, 3.2, -2.2);
  scene.add(rimMint);

  const fillCyan = new THREE.PointLight(0x30b8ff, 4.5, 14);
  fillCyan.position.set(-3.8, 0.5, 2.8);
  scene.add(fillCyan);

  // Root Assembly (supports smooth 360-degree user drag turntable + subtle pointer tracking)
  const rig = new THREE.Group();
  rig.position.y = 0.06;
  scene.add(rig);

  // Build our Turnaround-Reconstructed Moler Sculpt
  const moler = createMolerSculpt();
  rig.add(moler);
  const rt = moler.userData.sculptRuntime;

  // Expanding Scanner Shockwave Ring (visible during interactive sweep)
  const waveMat = new THREE.MeshBasicMaterial({
    color: 0x22e5c7,
    transparent: true,
    opacity: 0.0,
    side: THREE.DoubleSide
  });
  const sweepWave = new THREE.Mesh(new THREE.RingGeometry(1.15, 1.32, 72), waveMat);
  sweepWave.rotation.x = Math.PI / 2;
  sweepWave.position.y = -0.58;
  rig.add(sweepWave);

  // 340 Floating Translucent Cache Clutter Cubes (matching the glowing amber & sky-blue cubes in MolerCleanup3D!)
  const COUNT = 340;
  const cubeGeo = new THREE.BoxGeometry(0.11, 0.11, 0.11);
  const cubeMat = new THREE.MeshPhysicalMaterial({
    roughness: 0.18,
    metalness: 0.15,
    clearcoat: 0.9,
    transparent: true,
    opacity: 0.88
  });
  const cubes = new THREE.InstancedMesh(cubeGeo, cubeMat, COUNT);
  rig.add(cubes);

  const clutterPalette = [
    new THREE.Color(0xffb443), // glowing amber cache cube
    new THREE.Color(0x47bfff), // sky-blue cache cube
    new THREE.Color(0xfa737a), // coral leftover
    new THREE.Color(0x36f0d5)  // mint sparkle
  ];

  const particleData = [];
  const dummy = new THREE.Object3D();

  for (let i = 0; i < COUNT; i++) {
    const angle = Math.random() * Math.PI * 2;
    const radius = 1.85 + Math.random() * 1.65;
    const yOffset = -0.55 + Math.random() * 1.95;
    const speed = 0.14 + Math.random() * 0.28;
    const scale = 0.35 + Math.random() * 0.95;

    particleData.push({
      angle,
      baseRadius: radius,
      yOffset,
      speed,
      scale,
      spin: (Math.random() - 0.5) * 1.9,
      sweptDelay: Math.random() * 0.45
    });

    cubes.setColorAt(i, clutterPalette[i % clutterPalette.length]);
  }
  if (cubes.instanceColor) cubes.instanceColor.needsUpdate = true;

  // Interactive Sweep State
  let isCleaned = false;
  let sweepProgress = 0;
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

  // Smooth 360-degree Drag-to-Inspect Turntable + Hover Head Tracking
  let isDragging = false;
  let dragStartX = 0;
  let dragYaw = 0;
  let targetDragYaw = 0;
  const pointer = { x: 0, y: 0, targetX: 0, targetY: 0 };

  canvas.addEventListener("pointerdown", (e) => {
    isDragging = true;
    dragStartX = e.clientX;
    canvas.setPointerCapture(e.pointerId);
  });

  canvas.addEventListener("pointermove", (e) => {
    const rect = container.getBoundingClientRect();
    pointer.targetX = ((e.clientX - rect.left) / rect.width) * 2 - 1;
    pointer.targetY = -(((e.clientY - rect.top) / rect.height) * 2 - 1);

    if (isDragging) {
      const dx = e.clientX - dragStartX;
      dragStartX = e.clientX;
      targetDragYaw += dx * 0.011;
    }
  });

  function endDrag() {
    isDragging = false;
  }
  canvas.addEventListener("pointerup", endDrag);
  canvas.addEventListener("pointercancel", endDrag);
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

  let visible = true;
  let rafId = 0;
  const clock = new THREE.Clock();
  let nextBlinkAt = 3.2;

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
    dragYaw += (targetDragYaw - dragYaw) * 0.12;
    sweepProgress += (sweepTarget - sweepProgress) * Math.min(1, dt * 2.5);

    // Combine user 360° turntable rotation with gentle alive breathing & cursor tilt
    rig.rotation.y = dragYaw + pointer.x * 0.24 + Math.sin(t * 0.5) * 0.06;
    rig.rotation.x = -pointer.y * 0.11;

    // Head tracks cursor smoothly; brush gently swishes faster during sweep!
    rt.headPivot.rotation.y = pointer.x * 0.28;
    rt.headPivot.rotation.x = -pointer.y * 0.15;
    rt.characterGroup.position.y = -0.34 + Math.sin(t * 1.7) * 0.025;

    const sweepSpeed = 1 + Math.abs(sweepTarget - sweepProgress) * 5.5;
    rt.orbitalPivot.rotation.y += dt * 0.28 * sweepSpeed;
    rt.ringSparkles.rotation.y -= dt * 0.45 * sweepSpeed;
    rt.brushPivot.rotation.z = -0.74 + Math.sin(t * 2.4 * sweepSpeed) * (0.06 + Math.abs(sweepTarget - sweepProgress) * 0.26);

    // Natural subtle eye blink every ~4.5s
    let blinkScale = 1.0;
    if (t > nextBlinkAt && t < nextBlinkAt + 0.16) {
      const p = (t - nextBlinkAt) / 0.16;
      blinkScale = Math.max(0.1, Math.abs(Math.cos(p * Math.PI)));
    } else if (t >= nextBlinkAt + 0.16) {
      nextBlinkAt = t + 3.4 + Math.random() * 2.8;
    }
    for (const eye of rt.eyes) {
      eye.scale.y = blinkScale;
    }

    // Scanner shockwave animation
    if (waveAnim > 0) {
      waveAnim += dt * 1.3;
      const s = 1 + waveAnim * 3.4;
      sweepWave.scale.set(s, s, 1);
      waveMat.opacity = Math.max(0, 0.78 * (1 - waveAnim));
      if (waveAnim >= 1) {
        waveAnim = 0;
        waveMat.opacity = 0;
      }
    }

    // Animate orbiting cache cubes cleanly into the vortex when swept
    for (let i = 0; i < COUNT; i++) {
      const p = particleData[i];
      p.angle += dt * p.speed * (1 + sweepProgress * 2.8);

      const localSweep = Math.max(0, Math.min(1, (sweepProgress - p.sweptDelay * 0.5) / 0.65));
      const radius = p.baseRadius * (1 - localSweep * 0.55) + localSweep * 0.28;
      const y = p.yOffset * (1 - localSweep * 0.85) + Math.sin(t * 1.3 + i) * 0.06;
      const curScale = p.scale * (1 - localSweep * 0.9);

      dummy.position.set(Math.cos(p.angle) * radius, y, Math.sin(p.angle) * radius);
      dummy.rotation.set(t * p.spin, p.angle, t * 0.7);
      dummy.scale.setScalar(Math.max(0.04, curScale));
      dummy.updateMatrix();
      cubes.setMatrixAt(i, dummy.matrix);
    }
    cubes.instanceMatrix.needsUpdate = true;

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
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = 0.55;

  const camera = new THREE.PerspectiveCamera(34, 1, 0.1, 60);
  camera.position.set(4.8, 4.9, 5.4);
  camera.lookAt(0, 0.15, 0);

  scene.add(new THREE.AmbientLight(0xaad2f0, 0.65));
  const dir = new THREE.DirectionalLight(0xffffff, 1.8);
  dir.position.set(5, 8, 4);
  scene.add(dir);

  const rim = new THREE.PointLight(0x22e5c7, 5, 16);
  rim.position.set(-4, 3, -3);
  scene.add(rim);

  const board = new THREE.Group();
  scene.add(board);

  // Brushed circular metallic platter matching MolerSpaceLens3D artwork!
  const platter = new THREE.Mesh(
    new THREE.CylinderGeometry(2.65, 2.75, 0.22, 72),
    new THREE.MeshPhysicalMaterial({ color: 0x3b4858, metalness: 0.85, roughness: 0.26, clearcoat: 0.5 })
  );
  platter.position.y = -0.14;
  board.add(platter);

  const platterLip = new THREE.Mesh(
    new THREE.TorusGeometry(2.68, 0.06, 16, 72),
    new THREE.MeshPhysicalMaterial({ color: 0x9ab0c4, metalness: 0.9, roughness: 0.22 })
  );
  platterLip.rotation.x = Math.PI / 2;
  platterLip.position.y = -0.04;
  board.add(platterLip);

  const FOLDERS = [
    { name: "Applications", path: "/Applications", size: "38.4 GB", x: -0.88, z: -0.52, w: 1.52, d: 1.38, h: 1.18, color: 0x22e5c7, hex: "#22e5c7" },
    { name: "Developer", path: "~/Library/Developer", size: "24.1 GB", x: 0.78, z: -0.62, w: 1.46, d: 1.16, h: 0.92, color: 0x29b8fa, hex: "#29b8fa" },
    { name: "Downloads", path: "~/Downloads", size: "11.8 GB", x: -0.96, z: 0.76, w: 1.24, d: 0.90, h: 0.64, color: 0xfa6b70, hex: "#fa6b70" },
    { name: "System Caches", path: "~/Library/Caches", size: "9.6 GB", x: 0.24, z: 0.76, w: 0.92, d: 0.90, h: 0.56, color: 0xffb33d, hex: "#ffb33d" },
    { name: "Docker & Builds", path: "~/Projects/node_modules", size: "6.2 GB", x: 1.16, z: 0.36, w: 0.72, d: 0.64, h: 0.44, color: 0x8f94ff, hex: "#8f94ff" },
    { name: "Mail & Archives", path: "~/Library/Mail", size: "4.4 GB", x: 1.12, z: 1.02, w: 0.70, d: 0.52, h: 0.34, color: 0x33d997, hex: "#33d997" }
  ];

  const blocks = [];
  for (const item of FOLDERS) {
    const mat = new THREE.MeshPhysicalMaterial({
      color: item.color,
      emissive: item.color,
      emissiveIntensity: 0.16,
      metalness: 0.1,
      roughness: 0.16,
      transmission: 0.45,
      clearcoat: 1.0,
      transparent: true,
      opacity: 0.92
    });
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(item.w, item.h, item.d), mat);
    mesh.position.set(item.x, item.h * 0.5, item.z);
    mesh.userData = { item, baseY: item.h * 0.5 };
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
    board.rotation.y = Math.sin(t * 0.25) * 0.16;

    for (const mesh of blocks) {
      const isSelected = mesh === activeMesh;
      const targetY = mesh.userData.baseY + (isSelected ? 0.34 : 0);
      mesh.position.y += (targetY - mesh.position.y) * 0.14;
      const targetEmissive = isSelected ? 0.45 : 0.14;
      mesh.material.emissiveIntensity += (targetEmissive - mesh.material.emissiveIntensity) * 0.14;
    }

    renderer.render(scene, camera);
  }
}

initHeroScene();
initSpaceLensScene();
