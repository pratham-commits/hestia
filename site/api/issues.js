// Server-only. Reads GITHUB_ISSUES_TOKEN.
// Creates one public GitHub issue. Never lists issues. Never echoes the token.

import {
  allowedOrigin,
  parseMessage,
  rateLimit,
  readJson,
  send,
  sendLimited,
  titleFrom,
} from "./origin.js";

const REPO = "pratham-commits/hestia";
const GITHUB_VERSION = "2022-11-28";

function issueBody(message) {
  return `${message}

---
Sent from the Hestia site. This report is public. Do not paste secrets. Add screenshots here with GitHub markdown if you have them.`;
}

async function createIssue(token, message) {
  const res = await fetch(`https://api.github.com/repos/${REPO}/issues`, {
    method: "POST",
    headers: {
      Accept: "application/vnd.github+json",
      Authorization: `Bearer ${token}`,
      "X-GitHub-Api-Version": GITHUB_VERSION,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      title: titleFrom(message),
      body: issueBody(message),
      labels: ["bug"],
    }),
  });
  if (!res.ok) {
    console.error("github issue", res.status);
    throw new Error("write");
  }
  const created = await res.json();
  const url =
    typeof created?.html_url === "string" &&
    created.html_url.startsWith(`https://github.com/${REPO}/issues/`)
      ? created.html_url
      : "";
  return { url };
}

export default async function handler(req, res) {
  res.setHeader("Cache-Control", "no-store");
  if (req.method !== "POST") {
    send(res, 405, { ok: false });
    return;
  }
  if (!allowedOrigin(req)) {
    send(res, 403, { ok: false });
    return;
  }
  const limited = rateLimit(req);
  if (limited.limited) {
    sendLimited(res, limited.retryAfter);
    return;
  }

  let body;
  try {
    body = await readJson(req);
  } catch {
    send(res, 400, { ok: false });
    return;
  }

  const parsed = parseMessage(body);
  if (parsed.skip) {
    send(res, 200, { ok: true });
    return;
  }
  if (parsed.error) {
    send(res, 400, { ok: false });
    return;
  }

  const token = process.env.GITHUB_ISSUES_TOKEN;
  if (!token) {
    send(res, 503, { ok: false });
    return;
  }

  try {
    const created = await createIssue(token, parsed.message);
    send(res, 200, { ok: true, url: created.url || undefined });
  } catch {
    send(res, 502, { ok: false });
  }
}

export { issueBody };
