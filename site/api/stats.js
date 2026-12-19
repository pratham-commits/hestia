const githubUrl =
  "https://api.github.com/repos/pratham-commits/hestia/releases?per_page=100";

function foldGithub(releases) {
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
    versions.push({
      version,
      file: asset && asset.name ? asset.name : null,
      downloads,
    });
    github += downloads;
  }
  return { versions, github };
}

/**
 * Hobby cannot query custom Download events (402). When a token can, fold
 * those clicks in with max() so GitHub file hits and site clicks are not
 * added twice.
 */
async function vercelDownloads() {
  const token = process.env.VERCEL_TOKEN || process.env.WEB_ANALYTICS_TOKEN;
  const projectId = process.env.VERCEL_PROJECT_ID;
  const teamId = process.env.VERCEL_ORG_ID;
  if (!token || !projectId) return null;
  const params = new URLSearchParams({
    projectId,
    filter: "eventName eq 'Download'",
  });
  if (teamId) params.set("teamId", teamId);
  try {
    const res = await fetch(
      `https://api.vercel.com/v1/query/web-analytics/events/count?${params}`,
      { headers: { Authorization: `Bearer ${token}` } },
    );
    if (!res.ok) return null;
    const data = await res.json();
    const n = Number(data?.data?.count ?? data?.total ?? data?.data);
    return Number.isFinite(n) ? n : null;
  } catch {
    return null;
  }
}

export default async function handler(_req, res) {
  try {
    const ghRes = await fetch(githubUrl, {
      headers: {
        Accept: "application/vnd.github+json",
        "User-Agent": "hestia-site",
      },
    });
    if (!ghRes.ok) {
      res.status(502).json({ error: "github" });
      return;
    }
    const folded = foldGithub(await ghRes.json());
    const vercel = await vercelDownloads();
    const total =
      vercel == null ? folded.github : Math.max(folded.github, vercel);
    res.setHeader("Cache-Control", "s-maxage=60, stale-while-revalidate=300");
    res.status(200).json({
      total,
      github: folded.github,
      vercel,
      versions: folded.versions,
    });
  } catch {
    res.status(500).json({ error: "stats" });
  }
}
