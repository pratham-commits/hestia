import assert from "node:assert/strict";
import test from "node:test";
import { allowedOrigin, parseMessage, titleFrom } from "./origin.js";
import handler, { issueBody } from "./issues.js";

function mockRes() {
  return {
    statusCode: 200,
    body: null,
    setHeader() {},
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
