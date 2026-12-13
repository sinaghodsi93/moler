const menu = document.querySelector(".menu");
const nav = document.querySelector("nav");
function toggleMenu(open) {
  menu.setAttribute("aria-expanded", String(open));
  nav.classList.toggle("open", open);
}
menu.addEventListener("click", () =>
  toggleMenu(!nav.classList.contains("open")),
);
document.addEventListener("click", (event) => {
  if (!menu.contains(event.target)) toggleMenu(false);
});
document.addEventListener("keydown", (event) => {
  if (event.key === "Escape" && nav.classList.contains("open")) {
    toggleMenu(false);
    menu.focus();
  }
});

const scenes = {
  Workshop: [
    "Moler sweeping glowing cubes from a disk in a tiny underground workshop",
    "Moler is a free, open-source Mac cleaner. Find old installers, caches and build files, then choose what to keep.",
  ],
  SortingRoom: [
    "Moler sorting cubes into two bins",
    "See what’s in your caches, reveal files in Finder and shield the ones you want to keep before cleaning.",
  ],
  Observatory: [
    "Moler inspecting a miniature city of glowing data blocks",
    "See your storage as a map. Follow the biggest tiles to find the folders taking up space on your Mac.",
  ],
};
const scene = document.querySelector("#scene");
const controls = document.querySelectorAll(".scenes button");
const description = document.querySelector(".intro p");
description.setAttribute("aria-live", "polite");
controls.forEach((button) =>
  button.addEventListener("click", () => {
    const name = button.dataset.image;
    controls.forEach((item) =>
      item.setAttribute("aria-pressed", String(item === button)),
    );
    scene.src = "assets/" + name + ".webp";
    [scene.alt, description.textContent] = scenes[name];
  }),
);
const captions = {
  "00-welcome":
    "Check free space, CPU and memory, then start a scan without deleting files.",
  "07-scanning":
    "Follow the three checks as Moler scans caches, previews maintenance tasks and totals the results.",
  "01-smart-care":
    "See how much space you could get back before you remove a single file.",
  "02-cleanup":
    "Check how much space you can reclaim, reveal files in Finder, and protect what you need.",
  "03-performance":
    "Choose which maintenance tasks to run. Moler remembers the ones you skip.",
  "04-space-lens":
    "Scan a folder or your whole disk, then zoom into the largest folders to see what’s inside.",
  "05-system-health":
    "Watch CPU activity, memory use, and network traffic as they change.",
  "06-settings":
    "Choose a menu bar metric, change the refresh interval, or update the Mole engine.",
};
const tabs = document.querySelectorAll(".tabs button");
const screenImage = document.querySelector(".screen img");
const dialog = document.querySelector("dialog");
const enlarged = dialog.querySelector("img");
tabs.forEach((tab) =>
  tab.addEventListener("click", () => {
    tabs.forEach((item) =>
      item.setAttribute("aria-pressed", String(item === tab)),
    );
    screenImage.src = "assets/" + tab.dataset.file + ".webp?v=109";
    screenImage.alt = "Moler — " + tab.textContent.trim() + " (sample data)";
    document.querySelector("#caption").textContent = captions[tab.dataset.file];
  }),
);
document.querySelector(".screen").addEventListener("click", () => {
  enlarged.src = screenImage.src;
  enlarged.alt = screenImage.alt;
  dialog.showModal();
  dialog.scrollTo(0, 0);
});
dialog.addEventListener("click", (event) => {
  if (event.target === dialog) dialog.close();
});

// Sample data only. Both levels use a 3:2 column split and a 2:1 row split.
const folders = {
  Movies: ["Footage", "Exports", "Recordings", "Trailers"],
  Pictures: ["Photos", "RAW", "Edits", "Screenshots"],
  Downloads: ["Installers", "Archives", "Videos", "Documents"],
  Projects: ["Builds", "Packages", "Assets", "Source"],
};
const tiles = document.querySelector(".tiles");
const home = document.querySelector(".crumbs button");
const readout = document.querySelector(".readout");
const weights = [6, 4, 3, 2];
function showFolder(folder = "", size = 100) {
  const names = folder ? folders[folder] : Object.keys(folders);
  const format = (value) => Number(value.toFixed(1)) + " GB";
  document.querySelector(".crumbs span").textContent = folder
    ? " / " + folder
    : "";
  document.querySelector(".crumbs strong").textContent = format(size);
  home.disabled = !folder;
  readout.textContent = folder
    ? "Sample disk · Choose Home to go back"
    : "Sample disk · Select a folder";
  tiles.replaceChildren(
    ...names.map((name, index) => {
      const amount = (size * weights[index]) / 15;
      const tile = document.createElement(folder ? "div" : "button");
      tile.textContent = name;
      const label = document.createElement("small");
      label.textContent = format(amount);
      tile.append(label);
      if (!folder)
        tile.addEventListener("click", () => {
          showFolder(name, amount);
          home.focus({ preventScroll: true });
        });
      return tile;
    }),
  );
}
home.addEventListener("click", () => {
  showFolder();
  tiles.firstChild.focus({ preventScroll: true });
});
showFolder();

const guide = document.querySelector("#first-open");
function openGuide() {
  if (location.hash === "#first-open") guide.open = true;
}
window.addEventListener("hashchange", openGuide);
document
  .querySelector(".note a")
  .addEventListener("click", () => (guide.open = true));
openGuide();

// Keep the bundled release link when GitHub is offline or rate-limited.
async function updateRelease() {
  const response = await fetch(
    "https://api.github.com/repos/sinaghodsi93/moler/releases/latest",
  );
  if (!response.ok) return;
  const release = await response.json();
  const dmg = release.assets.find((asset) =>
    asset.name.endsWith("-universal.dmg"),
  );
  const current = document.querySelector(".release span").textContent;
  if (
    !dmg ||
    release.tag_name.localeCompare(current, "en", { numeric: true }) <= 0
  )
    return;
  document.querySelector(".release span").textContent = release.tag_name;
  document.querySelector(".release").href = release.html_url;
  document
    .querySelectorAll(".download, .mini")
    .forEach((link) => (link.href = dmg.browser_download_url));
}
updateRelease().catch(() => {});
