// Server-only. Reads NOTION_TOKEN and NOTION_DATABASE_ID.
// Writes one private Notion row. Never lists feedback.

const NOTION_VERSION = "2022-06-28";
const MAX_MESSAGE = 4000;
const TITLE_MAX = 80;
const RICH_TEXT_MAX = 2000;

const jsonHeaders = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
};

function send(res, status, body) {
  res.setHeader("Cache-Control", jsonHeaders["cache-control"]);
  res.status(status).json(body);
}

function allowedOrigin(req) {
  const origin = req.headers.origin;
  if (!origin) return false;
  try {
    const url = new URL(origin);
    const host = String(req.headers.host || "");
    if (host && url.host === host) return true;
    return (
      url.hostname === "hestia-mac.vercel.app" ||
      url.hostname === "hestia-ruddy.vercel.app"
    );
  } catch {
    return false;
  }
}

function notionHeaders(token) {
  return {
    Authorization: `Bearer ${token}`,
    "Notion-Version": NOTION_VERSION,
    "Content-Type": "application/json",
  };
}

function titleFrom(message) {
  const line = message.split("\n").find((row) => row.trim()) || "Feedback";
  const text = line.trim();
  if (text.length <= TITLE_MAX) return text;
  return `${text.slice(0, TITLE_MAX - 1).trimEnd()}…`;
}

function richTextChunks(message) {
  const chunks = [];
  for (let i = 0; i < message.length; i += RICH_TEXT_MAX) {
    chunks.push(message.slice(i, i + RICH_TEXT_MAX));
  }
  return chunks.length > 0 ? chunks : [""];
}

async function readJson(req) {
  if (req.body && typeof req.body === "object") return req.body;
  if (typeof req.body === "string" && req.body) {
    return JSON.parse(req.body);
  }
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const raw = Buffer.concat(chunks).toString("utf8");
  if (!raw) return {};
  return JSON.parse(raw);
}

function parseMessage(body) {
  if (body && typeof body.website === "string" && body.website.trim()) {
    return { skip: true };
  }
  const message = typeof body?.message === "string" ? body.message.trim() : "";
  if (message.length < 2) return { error: "message" };
  if (message.length > MAX_MESSAGE) return { error: "message" };
  return { message };
}

let titleKeyCache = null;

async function titleProperty(token, databaseId) {
  if (titleKeyCache) return titleKeyCache;
  const res = await fetch(
    `https://api.notion.com/v1/databases/${databaseId}`,
    { headers: notionHeaders(token) },
  );
  if (!res.ok) throw new Error("database");
  const db = await res.json();
  const entry = Object.entries(db.properties || {}).find(
    ([, prop]) => prop && prop.type === "title",
  );
  if (!entry) throw new Error("title");
  titleKeyCache = entry[0];
  return titleKeyCache;
}

async function writeNotion(token, databaseId, message) {
  const titleKey = await titleProperty(token, databaseId);
  const res = await fetch("https://api.notion.com/v1/pages", {
    method: "POST",
    headers: notionHeaders(token),
    body: JSON.stringify({
      parent: { database_id: databaseId },
      properties: {
        [titleKey]: {
          title: [{ type: "text", text: { content: titleFrom(message) } }],
        },
      },
      children: richTextChunks(message).map((content) => ({
        object: "block",
        type: "paragraph",
        paragraph: {
          rich_text: [{ type: "text", text: { content } }],
        },
      })),
    }),
  });
  if (!res.ok) throw new Error("write");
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

  const token = process.env.NOTION_TOKEN;
  const databaseId = process.env.NOTION_DATABASE_ID;
  if (!token || !databaseId) {
    send(res, 503, { ok: false });
    return;
  }

  try {
    await writeNotion(token, databaseId, parsed.message);
    send(res, 200, { ok: true });
  } catch {
    send(res, 502, { ok: false });
  }
}

export { allowedOrigin, parseMessage, titleFrom };
