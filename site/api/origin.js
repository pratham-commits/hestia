const jsonHeaders = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
};

const MAX_MESSAGE = 4000;
const TITLE_MAX = 80;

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

function titleFrom(message, fallback = "Report") {
  const line = message.split("\n").find((row) => row.trim()) || fallback;
  const text = line.trim();
  if (text.length <= TITLE_MAX) return text;
  return `${text.slice(0, TITLE_MAX - 1).trimEnd()}…`;
}

export {
  MAX_MESSAGE,
  TITLE_MAX,
  allowedOrigin,
  jsonHeaders,
  parseMessage,
  readJson,
  send,
  titleFrom,
};
