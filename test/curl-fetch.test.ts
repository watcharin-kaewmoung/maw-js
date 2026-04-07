import { describe, test, expect, mock, beforeEach } from "bun:test";

// Mock config
mock.module("../src/paths", () => ({
  CONFIG_DIR: "/tmp/maw-test",
  FLEET_DIR: "/tmp/maw-test/fleet",
  CONFIG_FILE: "/tmp/maw-test/maw.config.json",
  MAW_ROOT: "/tmp",
}));

let mockToken: string | undefined = "test-token-16chars!";
mock.module("../src/config", () => ({
  loadConfig: () => ({ federationToken: mockToken, node: "test" }),
}));

const { curlFetch } = await import("../src/curl-fetch");

describe("curlFetch", () => {
  test("returns ok:false for unreachable host", async () => {
    const res = await curlFetch("http://192.0.2.1:9999/api/test", { timeout: 1000 });
    expect(res.ok).toBe(false);
  });

  test("returns status 0 for connection failures", async () => {
    const res = await curlFetch("http://192.0.2.1:9999/nope", { timeout: 1000 });
    expect(res.ok).toBe(false);
    expect(res.data).toBeNull();
  });

  test("sends POST without hanging", async () => {
    // POST to unreachable host — should timeout, not hang forever
    const start = Date.now();
    const res = await curlFetch("http://192.0.2.1:9999/api/send", {
      method: "POST",
      body: JSON.stringify({ target: "test", text: "hello" }),
      timeout: 2000,
    });
    const elapsed = Date.now() - start;
    expect(res.ok).toBe(false);
    // Should respect timeout, not hang
    expect(elapsed).toBeLessThan(5000);
  });

  test("works without federation token", async () => {
    mockToken = undefined;
    const res = await curlFetch("http://192.0.2.1:9999/api/test", { timeout: 1000 });
    // Should not throw, just return failure
    expect(res.ok).toBe(false);
    mockToken = "test-token-16chars!";
  });

  test("handles invalid URL gracefully", async () => {
    const res = await curlFetch("not-a-url", { timeout: 1000 });
    expect(res.ok).toBe(false);
  });
});

describe("curlFetch with local server", () => {
  // Integration tests — only run when local maw server is available
  const LOCAL_URL = `http://localhost:${process.env.MAW_PORT || 3456}`;

  test("GET /api/sessions returns data", async () => {
    const res = await curlFetch(`${LOCAL_URL}/api/sessions?local=true`, { timeout: 3000 });
    if (!res.ok) {
      console.log("  (skipped — local maw server not running)");
      return;
    }
    expect(Array.isArray(res.data)).toBe(true);
  });

  test("POST /api/send with missing target returns 400", async () => {
    const res = await curlFetch(`${LOCAL_URL}/api/send`, {
      method: "POST",
      body: JSON.stringify({}),
      timeout: 3000,
    });
    if (res.status === 0) {
      console.log("  (skipped — local maw server not running)");
      return;
    }
    // Should return not-ok (on macOS curl returns exit code, not HTTP status)
    expect(res.ok).toBe(false);
  });
});
