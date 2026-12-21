const repo = "pratham-commits/hestia";
const githubHeaders = {
  Accept: "application/vnd.github+json",
  "User-Agent": "hestia-site",
};

export type DmgRelease = {
  version: string;
  file: string;
  url: string;
  downloads: number;
};

export type CatalogRelease = {
  version: string;
  tag: string;
  name: string;
  published: string;
  htmlUrl: string;
  changelog: string[];
  dmg: { file: string; url: string; downloads: number } | null;
};

const fallbackDmg: DmgRelease = {
  version: "0.0.3",
  file: "Hestia-0.0.3.dmg",
  url: "https://github.com/pratham-commits/hestia/releases/download/v0.0.3/Hestia-0.0.3.dmg",
  downloads: 0,
};

type GithubAsset = {
  name?: string;
  browser_download_url?: string;
  download_count?: number;
};

type GithubRelease = {
  draft?: boolean;
  prerelease?: boolean;
  tag_name?: string;
  name?: string;
  body?: string | null;
  html_url?: string;
  published_at?: string | null;
  assets?: GithubAsset[];
};

function versionOf(tag: string): string {
  return tag.replace(/^v/, "");
}

function dmgAsset(assets: GithubAsset[] | undefined): GithubAsset | undefined {
  return (assets ?? []).find((row) => row.name?.endsWith(".dmg"));
}

/** Short product notes. Nothing about signing. */
const notesByVersion: Record<string, string[]> = {
  "0.0.4": [
    "Removing an app also previews its strictly matched leftovers.",
    "Unchecked leftovers stay on disk.",
    "System apps stay undeletable.",
  ],
  "0.0.3": [
    "Finds leftover installer files.",
    "The map can show which app a folder belongs to.",
  ],
  "0.0.2": [
    "Move files to Trash.",
    "Jobs for leftovers, large files, Homebrew, and plugins.",
  ],
  "0.0.1": ["Map of the disk.", "List view."],
};

export function versionNotes(version: string): string[] {
  return notesByVersion[version] ?? [];
}

export function downloadLabel(n: number): string {
  const count = Number.isFinite(n) ? n : 0;
  return count === 1 ? "1 download" : `${count} downloads`;
}

function catalogRow(row: GithubRelease): CatalogRelease | null {
  if (row.draft) return null;
  const tag = String(row.tag_name ?? "");
  if (!tag) return null;
  const version = versionOf(tag);
  const asset = dmgAsset(row.assets);
  const dmg =
    asset?.name && asset.browser_download_url
      ? {
          file: asset.name,
          url: asset.browser_download_url,
          downloads: Number(asset.download_count) || 0,
        }
      : null;
  return {
    version,
    tag,
    name: row.name?.trim() || version,
    published: row.published_at ?? "",
    htmlUrl: row.html_url || `https://github.com/${repo}/releases/tag/${tag}`,
    changelog: versionNotes(version),
    dmg,
  };
}

async function githubReleases(): Promise<GithubRelease[]> {
  const res = await fetch(`https://api.github.com/repos/${repo}/releases?per_page=100`, {
    headers: githubHeaders,
  });
  if (!res.ok) return [];
  const data: unknown = await res.json();
  return Array.isArray(data) ? (data as GithubRelease[]) : [];
}

export async function listCatalog(): Promise<CatalogRelease[]> {
  const rows = await githubReleases();
  return rows.map(catalogRow).filter((row): row is CatalogRelease => row !== null);
}

export function latestFromCatalog(catalog: CatalogRelease[]): DmgRelease {
  const withDmg = catalog.find((row) => row.dmg);
  if (!withDmg?.dmg) return fallbackDmg;
  return {
    version: withDmg.version,
    file: withDmg.dmg.file,
    url: withDmg.dmg.url,
    downloads: withDmg.dmg.downloads,
  };
}

export async function latestDmg(): Promise<DmgRelease> {
  return latestFromCatalog(await listCatalog());
}

export function githubDownloadSum(catalog: CatalogRelease[]): number {
  return catalog.reduce((sum, row) => sum + (row.dmg?.downloads ?? 0), 0);
}

/** Shown date, Asia/Calcutta wall clock of the GitHub timestamp. */
export function publishedLabel(iso: string): string {
  if (!iso) return "";
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "";
  return new Intl.DateTimeFormat("en-GB", {
    day: "numeric",
    month: "short",
    year: "numeric",
    timeZone: "Asia/Calcutta",
  }).format(date);
}
