import type { Hono } from "hono";
import { serveStatic } from "hono/bun";
import { federationView } from "./federation";
import { timemachineView } from "./timemachine";
import { demoView } from "./demo";
import { join } from "path";

// UI moved to Soul-Brews-Studio/maw-ui (dev server on :5173).
// Only keep standalone HTML views that are self-contained.
export function mountViews(app: Hono) {
  app.route("/demo", demoView);
  app.route("/timemachine", timemachineView);
  app.route("/federation", federationView);

  // Serve built office UI static files
  const uiRoot = join(import.meta.dir, "../../ui/office");
  app.use("/assets/*", serveStatic({ root: uiRoot }));
  app.use("/favicon.svg", serveStatic({ root: uiRoot }));
  app.get("/", (c) => {
    const html = Bun.file(join(uiRoot, "index.html"));
    return c.body(html.stream(), { headers: { "Content-Type": "text/html" } });
  });
}
