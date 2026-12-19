/** Latest unsigned GitHub DMG, with a pinned fallback. */
export type DmgRelease = {
  version: string;
  file: string;
  url: string;
};

const fallback: DmgRelease = {
  version: "0.0.3",
  file: "Hestia-0.0.3.dmg",
  url: "https://github.com/pratham-commits/hestia/releases/download/v0.0.3/Hestia-0.0.3.dmg",
};

/** Reads the latest `.dmg` on the GitHub release. Falls back to 0.0.3. */
export async function latestDmg(): Promise<DmgRelease> {
  try {
    const res = await fetch(
      "https://api.github.com/repos/pratham-commits/hestia/releases/latest",
      {
        headers: {
          Accept: "application/vnd.github+json",
          "User-Agent": "hestia-site",
        },
      },
    );
    if (!res.ok) return fallback;
    const data: {
      tag_name?: string;
      assets?: { name?: string; browser_download_url?: string }[];
    } = await res.json();
    const asset = (data.assets ?? []).find((row) => row.name?.endsWith(".dmg"));
    if (!asset?.name || !asset.browser_download_url) return fallback;
    const version = String(data.tag_name ?? "").replace(/^v/, "") || fallback.version;
    return { version, file: asset.name, url: asset.browser_download_url };
  } catch {
    return fallback;
  }
}
