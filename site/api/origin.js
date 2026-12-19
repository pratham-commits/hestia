const jsonHeaders = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
};

const MAX_MESSAGE = 4000;
const TITLE_MAX = 80;
const RATE_MAX = 5;
const RATE_WINDOW_MS = 10 * 60 * 1000;
const rateHits = new Map();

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

function clientIp(req) {
  const forwarded = String(req.headers["x-forwarded-for"] || "");
  const first = forwarded.split(",")[0].trim();
  if (first) return first;
  const real = String(req.headers["x-real-ip"] || "").trim();
  if (real) return real;
  return String(req.socket?.remoteAddress || "unknown");
}

function pruneRateHits(now) {
  if (rateHits.size < 400) return;
  for (const [key, row] of rateHits) {
    if (now - row.start >= RATE_WINDOW_MS) rateHits.delete(key);
  }
}

function resetRateLimitForTests() {
  rateHits.clear();
}

function rateLimit(req) {
  const ip = clientIp(req);
  const now = Date.now();
  pruneRateHits(now);
  let row = rateHits.get(ip);
  if (!row || now - row.start >= RATE_WINDOW_MS) {
    row = { start: now, count: 0 };
    rateHits.set(ip, row);
  }
  row.count += 1;
  if (row.count > RATE_MAX) {
    return {
      limited: true,
      retryAfter: Math.max(1, Math.ceil((row.start + RATE_WINDOW_MS - now) / 1000)),
    };
  }
  return { limited: false };
}

function sendLimited(res, retryAfter) {
  res.setHeader("Retry-After", String(retryAfter));
  send(res, 429, { ok: false });
}

function titleFrom(message, fallback = "Report") {
  const line = message.split("\n").find((row) => row.trim()) || fallback;
  const text = line.trim();
  if (text.length <= TITLE_MAX) return text;
  return `${text.slice(0, TITLE_MAX - 1).trimEnd()}…`;
}

export {
  MAX_MESSAGE,
  RATE_MAX,
  TITLE_MAX,
  allowedOrigin,
  jsonHeaders,
  parseMessage,
  rateLimit,
  readJson,
  resetRateLimitForTests,
  send,
  sendLimited,
  titleFrom,
};
