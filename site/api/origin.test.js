import assert from "node:assert/strict";
import test from "node:test";
import {
  allowedOrigin,
  parseMessage,
  RATE_MAX,
  rateLimit,
  resetRateLimitForTests,
  titleFrom,
} from "./origin.js";
import handler, { issueBody } from "./issues.js";

function mockRes() {
  return {
    statusCode: 200,
    body: null,
    headers: {},
    setHeader(key, value) {
      this.headers[key] = value;
    },
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
}

function postReq(ip = "203.0.113.8") {
  return {
    method: "POST",
    headers: {
      origin: "https://hestia-mac.vercel.app",
      host: "hestia-mac.vercel.app",
      "x-forwarded-for": ip,
    },
    body: { message: "Hestia lab test", website: "" },
  };
}

test("allows the request host and production hosts", () => {
  assert.equal(
    allowedOrigin({
      headers: {
        origin: "https://hestia-mac.vercel.app",
        host: "hestia-mac.vercel.app",
      },
    }),
    true,
  );
  assert.equal(
    allowedOrigin({
      headers: {
        origin: "https://preview.example",
        host: "preview.example",
      },
    }),
    true,
  );
  assert.equal(
    allowedOrigin({
      headers: { origin: "https://evil.example", host: "hestia-mac.vercel.app" },
    }),
    false,
  );
});

test("parseMessage rejects empty notes and skips honeypots", () => {
  assert.deepEqual(parseMessage({ message: "  " }), { error: "message" });
  assert.deepEqual(parseMessage({ message: "ok", website: "https://spam" }), {
    skip: true,
  });
  assert.deepEqual(parseMessage({ message: "  Disk map is blank.  " }), {
    message: "Disk map is blank.",
  });
});

test("titleFrom uses the first line", () => {
  assert.equal(titleFrom("Map is blank\nMore"), "Map is blank");
});

test("issueBody warns that the report is public", () => {
  const body = issueBody("Map is blank");
  assert.match(body, /Map is blank/);
  assert.match(body, /public/);
  assert.match(body, /Do not paste secrets/);
  assert.match(body, /GitHub markdown/);
});

test("issues API is 503 when GITHUB_ISSUES_TOKEN is missing", async () => {
  resetRateLimitForTests();
  const prev = process.env.GITHUB_ISSUES_TOKEN;
  delete process.env.GITHUB_ISSUES_TOKEN;
  try {
    const res = mockRes();
    await handler(
      {
        method: "POST",
        headers: {
          origin: "https://hestia-mac.vercel.app",
          host: "hestia-mac.vercel.app",
        },
        body: { message: "Hestia lab test", website: "" },
      },
      res,
    );
    assert.equal(res.statusCode, 503);
    assert.deepEqual(res.body, { ok: false });
  } finally {
    if (prev !== undefined) process.env.GITHUB_ISSUES_TOKEN = prev;
    else delete process.env.GITHUB_ISSUES_TOKEN;
  }
});

test("rateLimit returns 429 after RATE_MAX hits from one IP", () => {
  resetRateLimitForTests();
  const req = {
    headers: { "x-forwarded-for": "198.51.100.20, 127.0.0.1" },
  };
  for (let i = 0; i < RATE_MAX; i += 1) {
    assert.equal(rateLimit(req).limited, false);
  }
  const blocked = rateLimit(req);
  assert.equal(blocked.limited, true);
  assert.ok(blocked.retryAfter >= 1);
  assert.equal(rateLimit({ headers: { "x-forwarded-for": "198.51.100.21" } }).limited, false);
});

test("issues API returns 429 without secrets", async () => {
  resetRateLimitForTests();
  const prev = process.env.GITHUB_ISSUES_TOKEN;
  delete process.env.GITHUB_ISSUES_TOKEN;
  try {
    for (let i = 0; i < RATE_MAX; i += 1) {
      const res = mockRes();
      await handler(postReq(), res);
      assert.notEqual(res.statusCode, 429);
    }
    const limited = mockRes();
    await handler(postReq(), limited);
    assert.equal(limited.statusCode, 429);
    assert.deepEqual(limited.body, { ok: false });
    assert.ok(limited.headers["Retry-After"]);
    assert.equal(JSON.stringify(limited.body).includes("ntn_"), false);
    assert.equal(JSON.stringify(limited.body).includes("ghp_"), false);
    assert.equal(JSON.stringify(limited.headers).includes("ntn_"), false);
  } finally {
    if (prev !== undefined) process.env.GITHUB_ISSUES_TOKEN = prev;
    else delete process.env.GITHUB_ISSUES_TOKEN;
  }
});
