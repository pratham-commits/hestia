window.va =
  window.va ||
  function () {
    (window.vaq = window.vaq || []).push(arguments);
  };

document.addEventListener("click", (event) => {
  const target = event.target;
  if (!(target instanceof Element)) return;
  const link = target.closest("a.download");
  if (!(link instanceof HTMLElement)) return;
  window.va("event", {
    name: "Download",
    data: {
      file: link.dataset.file || "",
      version: link.dataset.version || "",
    },
  });
});

function label(n) {
  const count = Number(n);
  if (!Number.isFinite(count)) return "";
  return count === 1 ? "1 download" : `${count} downloads`;
}

function apply(payload) {
  if (!payload) return;
  const total = document.querySelector("[data-total-downloads]");
  if (total && payload.total != null) total.textContent = label(payload.total);
  for (const row of payload.versions || []) {
    const el = document.querySelector(
      `[data-version-downloads="${row.version}"]`,
    );
    if (el && row.downloads != null) el.textContent = label(row.downloads);
  }
}

function fromGithub(releases) {
  const versions = [];
  let github = 0;
  for (const row of releases) {
    if (!row || row.draft) continue;
    const asset = (row.assets || []).find(
      (item) => typeof item.name === "string" && item.name.endsWith(".dmg"),
    );
    const downloads = Number(asset && asset.download_count) || 0;
    const version = String(row.tag_name || "").replace(/^v/, "");
    if (!version) continue;
    versions.push({ version, downloads });
    github += downloads;
  }
  return { total: github, github, versions };
}

async function refresh() {
  try {
    const res = await fetch("/api/stats");
    if (res.ok) {
      apply(await res.json());
      return;
    }
  } catch {
    /* GitHub next. */
  }
  try {
    const res = await fetch(
      "https://api.github.com/repos/pratham-commits/hestia/releases?per_page=100",
      { headers: { Accept: "application/vnd.github+json" } },
    );
    if (!res.ok) return;
    apply(fromGithub(await res.json()));
  } catch {
    /* Keep the build-time counts. */
  }
}

refresh();
