// Server-only. Reads NOTION_TOKEN and NOTION_DATABASE_ID.
// Writes one private Notion row. Never lists feedback.

import {
  allowedOrigin,
  parseMessage,
  rateLimit,
  readJson,
  send,
  sendLimited,
  titleFrom,
} from "./origin.js";

const NOTION_VERSION = "2025-09-03";
const RICH_TEXT_MAX = 2000;

function notionHeaders(token) {
  return {
    Authorization: `Bearer ${token}`,
    "Notion-Version": NOTION_VERSION,
    "Content-Type": "application/json",
  };
}

function notionId(raw) {
  const hex = String(raw || "")
    .replace(/-/g, "")
    .toLowerCase();
  if (!/^[0-9a-f]{32}$/.test(hex)) return String(raw || "").trim();
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}

function richTextChunks(message) {
  const chunks = [];
  for (let i = 0; i < message.length; i += RICH_TEXT_MAX) {
    chunks.push(message.slice(i, i + RICH_TEXT_MAX));
  }
  return chunks.length > 0 ? chunks : [""];
}

function pageChildren(message) {
  return richTextChunks(message).map((content) => ({
    object: "block",
    type: "paragraph",
    paragraph: {
      rich_text: [{ type: "text", text: { content } }],
    },
  }));
}

function titleKeyFrom(properties) {
  const entry = Object.entries(properties || {}).find(
    ([, prop]) => prop && prop.type === "title",
  );
  return entry ? entry[0] : "Name";
}

async function notionGet(token, path) {
  return fetch(`https://api.notion.com/v1/${path}`, {
    headers: notionHeaders(token),
  });
}

async function createPage(token, body) {
  const res = await fetch("https://api.notion.com/v1/pages", {
    method: "POST",
    headers: notionHeaders(token),
    body: JSON.stringify(body),
  });
  if (!res.ok) {
    console.error("notion write", res.status);
    throw new Error("write");
  }
}

async function writeToDataSource(token, dataSourceId, message) {
  const dsRes = await notionGet(token, `data_sources/${dataSourceId}`);
  const ds = dsRes.ok ? await dsRes.json() : {};
  const titleKey = titleKeyFrom(ds.properties);
  await createPage(token, {
    parent: { type: "data_source_id", data_source_id: dataSourceId },
    properties: {
      [titleKey]: {
        title: [{ type: "text", text: { content: titleFrom(message, "Feedback") } }],
      },
    },
    children: pageChildren(message),
  });
}

async function writeNotion(token, rawId, message) {
  const id = notionId(rawId);
  const dbRes = await notionGet(token, `databases/${id}`);
  if (dbRes.ok) {
    const db = await dbRes.json();
    const dataSourceId = db.data_sources?.[0]?.id;
    if (!dataSourceId) throw new Error("data_source");
    await writeToDataSource(token, dataSourceId, message);
    return;
  }
  console.error("notion database", dbRes.status);
  const pageRes = await notionGet(token, `pages/${id}`);
  if (!pageRes.ok) {
    console.error("notion page", pageRes.status);
    throw new Error("not_connected");
  }
  await createPage(token, {
    parent: { page_id: id },
    properties: {
      title: {
        title: [{ type: "text", text: { content: titleFrom(message, "Feedback") } }],
      },
    },
    children: pageChildren(message),
  });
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

  const token = process.env.NOTION_TOKEN;
  const databaseId = notionId(process.env.NOTION_DATABASE_ID);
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

export { allowedOrigin, notionId, parseMessage, titleFrom };
