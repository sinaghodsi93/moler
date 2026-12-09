(() => {
  const SCREENS = {
    "smart-care": {
      src: "assets/01-smart-care.jpg",
      alt: "Moler Smart Care screen with 3D mascot and orbital Scan button",
      caption: "Smart Care — One intelligent sweep across caches, maintenance, installers & dev clutter."
    },
    cleanup: {
      src: "assets/02-cleanup.jpg",
      alt: "Moler Cleanup screen with progressive Scan Options disclosure",
      caption: "Cleanup — Dry-run preview with interactive Donut breakdown & one-click Whitelist protection."
    },
    "space-lens": {
      src: "assets/04-space-lens.jpg",
      alt: "Moler Space Lens screen with 3D peeking mascot and quick folder locations",
      caption: "Space Lens — Interactive 2D visual storage treemap and Largest Files spotlight."
    },
    "system-health": {
      src: "assets/05-system-health.jpg",
      alt: "Moler System Health live cockpit with CPU cores, Memory Composition, and Free Up RAM",
      caption: "System Health — Live CPU cores, Memory Composition donut, Disk I/O & one-click Free Up RAM."
    },
    performance: {
      src: "assets/03-performance.jpg",
      alt: "Moler Performance and Maintenance screen with 19 toggles and Free Up RAM",
      caption: "Performance & Maintenance — 19 safe macOS maintenance routines plus instant Free Up RAM."
    },
    settings: {
      src: "assets/06-settings.jpg",
      alt: "Moler Settings screen controlling Launch at Login, Menu Bar monitor, Touch ID, and Mole engine",
      caption: "Settings — Launch at Login, custom Moler Menu Bar monitor, Touch ID for sudo & engine updates."
    }
  };

  const tabs = Array.from(document.querySelectorAll(".tab-pill"));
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

  // Gracefully sync latest GitHub release DMG & star count without blocking initial paint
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
              meta.textContent = `Universal DMG (${mb} MB) · Apple Silicon & Intel · macOS 14 Sonoma & later · Free GPL-3.0`;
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
      // Graceful degradation: static v1.0.6 DMG link already works offline/rate-limited
    }
  }

  syncGitHubMetadata();
})();
