(() => {
  const SCREENS = {
    "smart-care": {
      src: "assets/01-smart-care.webp",
      alt: "Moler Smart Care screen with 3D mascot and orbital Scan button",
      caption: "Smart Care runs caches, maintenance checks, and leftover scans together behind a live 3-stage progress bar."
    },
    cleanup: {
      src: "assets/02-cleanup.webp",
      alt: "Moler Cleanup screen with Scan Options disclosure",
      caption: "Cleanup previews every cache and leftover in an interactive Donut breakdown with one-click Whitelist shields."
    },
    "space-lens": {
      src: "assets/04-space-lens.webp",
      alt: "Moler Space Lens screen with 3D peeking mascot",
      caption: "Space Lens maps your startup disk or any folder in a proportional 2D treemap with a Largest Files spotlight."
    },
    "system-health": {
      src: "assets/05-system-health.webp",
      alt: "Moler System Health cockpit with CPU cores, Memory Composition, and Free Up RAM",
      caption: "System Health streams per-core CPU bars, Memory Composition, Disk I/O, Network, Battery, and one-click Free Up RAM."
    },
    performance: {
      src: "assets/03-performance.webp",
      alt: "Moler Performance and Maintenance screen with 19 toggles and Free Up RAM",
      caption: "Performance gives you 19 safe macOS maintenance routines with dry-run previews and persistent skip switches."
    },
    settings: {
      src: "assets/06-settings.webp",
      alt: "Moler Settings screen controlling Launch at Login, Menu Bar monitor, Touch ID, and Mole engine",
      caption: "Settings controls Launch at Login, the custom Moler Menu Bar monitor, Touch ID for sudo, and automatic engine updates."
    }
  };

  const tabs = Array.from(document.querySelectorAll(".rail-item"));
  const img = document.getElementById("screen-image");
  const caption = document.getElementById("screen-caption");

  function selectScreen(key) {
    const info = SCREENS[key];
    if (!info || !img || !caption) return;

    tabs.forEach((btn) => {
      const active = btn.dataset.screen === key;
      btn.classList.toggle("is-active", active);
      btn.setAttribute("aria-selected", active ? "true" : "false");
    });

    img.classList.add("is-fading");
    const preloader = new Image();
    preloader.onload = () => {
      img.src = info.src;
      img.alt = info.alt;
      caption.textContent = info.caption;
      img.classList.remove("is-fading");
    };
    preloader.onerror = () => {
      img.classList.remove("is-fading");
    };
    preloader.src = info.src;
  }

  tabs.forEach((btn) => {
    btn.addEventListener("click", () => selectScreen(btn.dataset.screen));
  });

  // Hero interactive Sweep Cache reveal + subtle pointer tilt
  const heroStage = document.getElementById("hero-stage");
  const heroTilt = document.getElementById("hero-tilt");
  const sweepBtn = document.getElementById("sweep-trigger");
  const sweepStatus = document.getElementById("sweep-status");
  const sweepDot = document.getElementById("sweep-dot");
  const sweepRing = document.getElementById("sweep-ring");
  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  if (heroStage && sweepBtn) {
    let cleaned = false;

    function toggleSweep() {
      cleaned = !cleaned;
      heroStage.classList.toggle("is-clean", cleaned);
      if (sweepDot) sweepDot.classList.toggle("is-clean", cleaned);
      if (sweepStatus) {
        sweepStatus.textContent = cleaned
          ? "0 B clutter — Mac drive swept clean"
          : "9.61 GB cache clutter orbiting";
      }
      sweepBtn.textContent = cleaned ? "Scatter clutter" : "Sweep cache";

      if (cleaned && sweepRing && !reducedMotion) {
        sweepRing.classList.remove("is-pulsing");
        void sweepRing.offsetWidth;
        sweepRing.classList.add("is-pulsing");
      }
    }

    sweepBtn.addEventListener("click", toggleSweep);

    if (heroTilt && !reducedMotion) {
      heroStage.addEventListener("pointermove", (e) => {
        if (e.pointerType !== "mouse") return;
        const rect = heroStage.getBoundingClientRect();
        const nx = ((e.clientX - rect.left) / rect.width) * 2 - 1;
        const ny = ((e.clientY - rect.top) / rect.height) * 2 - 1;
        heroTilt.style.transform = `rotateY(${(nx * 3.2).toFixed(2)}deg) rotateX(${(-ny * 3.2).toFixed(2)}deg) scale(1.015)`;
      });
      heroStage.addEventListener("pointerleave", () => {
        heroTilt.style.transform = "";
      });
    }
  }

  // Space Lens interactive storage block pins
  const pins = Array.from(document.querySelectorAll(".block-pin"));
  const tmName = document.getElementById("treemap-name");
  const tmPath = document.getElementById("treemap-path");
  const tmSize = document.getElementById("treemap-size");
  const tmSwatch = document.getElementById("treemap-swatch");

  function selectPin(pin) {
    pins.forEach((p) => {
      const active = p === pin;
      p.classList.toggle("is-active", active);
      p.setAttribute("aria-pressed", active ? "true" : "false");
    });
    if (tmName) tmName.textContent = pin.dataset.name || "";
    if (tmPath) tmPath.textContent = pin.dataset.path || "";
    if (tmSize) tmSize.textContent = pin.dataset.size || "";
    if (tmSwatch && pin.dataset.color) tmSwatch.style.background = pin.dataset.color;
  }

  pins.forEach((pin) => {
    pin.addEventListener("mouseenter", () => selectPin(pin));
    pin.addEventListener("focus", () => selectPin(pin));
    pin.addEventListener("click", () => selectPin(pin));
  });

  async function syncGitHubMetadata() {
    try {
      const [relRes, repoRes] = await Promise.all([
        fetch("https://api.github.com/repos/sinaghodsi93/moler/releases/latest"),
        fetch("https://api.github.com/repos/sinaghodsi93/moler")
      ]);

      if (relRes.ok) {
        const rel = await relRes.json();
        const tag = rel.tag_name;
        const dmg = Array.isArray(rel.assets)
          ? rel.assets.find((a) => typeof a.name === "string" && a.name.endsWith(".dmg"))
          : null;

        if (tag) {
          const navVer = document.getElementById("nav-version");
          const dlLabel = document.getElementById("download-label");
          if (navVer) navVer.textContent = tag;
          if (dlLabel) dlLabel.textContent = `Download Moler ${tag}`;
        }
        if (dmg && dmg.browser_download_url) {
          const dlBtn = document.getElementById("download-cta");
          if (dlBtn) dlBtn.href = dmg.browser_download_url;
          if (typeof dmg.size === "number" && dmg.size > 0) {
            const mb = (dmg.size / (1024 * 1024)).toFixed(1);
            const meta = document.getElementById("download-meta");
            if (meta) {
              meta.textContent = `Universal macOS DMG (${mb} MB) for Apple Silicon and Intel Macs running macOS 14 Sonoma through macOS 27. Free under GPL-3.0.`;
            }
          }
        }
      }

      if (repoRes.ok) {
        const repo = await repoRes.json();
        const stars = document.getElementById("star-count");
        if (stars && typeof repo.stargazers_count === "number" && repo.stargazers_count > 0) {
          stars.textContent = `★ ${repo.stargazers_count}`;
          stars.hidden = false;
        }
      }
    } catch {
      // Static v1.0.6 DMG URL remains ready offline or when API-rate-limited
    }
  }

  syncGitHubMetadata();
})();
