/**
 * Share links for Դասացուցակ: the apple-app-site-association file (universal links for /s/*)
 * and the /s/ fallback page for people without the app. The shared item lives in the URL fragment
 * (base64url of raw-deflate JSON, see SharePackage+Link.swift), so it never reaches this server.
 */
const TEAM_ID = process.env.APPLE_TEAM_ID || "52BY9G622H";
const BUNDLE_ID = process.env.BUNDLE_ID || "com.sociofriend.dasacucak";
const APP_STORE_URL = process.env.APP_STORE_URL || "";

const aasa = JSON.stringify({
  applinks: { details: [{ appIDs: [`${TEAM_ID}.${BUNDLE_ID}`], components: [{ "/": "/s/*", comment: "Shared items" }] }] },
});

const page = `<!doctype html>
<html lang="hy">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Դասացուցակ</title>
<style>
  :root { color-scheme: light dark; --bg: #fff7ef; --card: #fff; --text: #1d1b19; --muted: #6f6a64; --accent: #ef7d32; }
  @media (prefers-color-scheme: dark) { :root { --bg: #17130f; --card: #241e19; --text: #f3ede7; --muted: #a79f97; } }
  body { margin: 0; font: 17px/1.45 -apple-system, system-ui, sans-serif; background: var(--bg); color: var(--text); }
  main { max-width: 480px; margin: 0 auto; padding: 32px 16px; }
  .card { background: var(--card); border-radius: 20px; padding: 20px; box-shadow: 0 6px 24px #0001; }
  h1 { font-size: 22px; margin: 0 0 4px; } .muted { color: var(--muted); font-size: 15px; }
  ul { padding-left: 20px; } pre { white-space: pre-wrap; font: inherit; margin: 12px 0 0; }
  a.button { display: block; text-align: center; background: var(--accent); color: #fff; text-decoration: none;
             font-weight: 600; padding: 14px; border-radius: 14px; margin-top: 16px; }
  [hidden] { display: none !important; }
  a.secondary { background: transparent; color: var(--accent); border: 1.5px solid var(--accent); }
</style>
</head>
<body>
<main>
  <div class="card">
    <div style="font-size:44px">🎁</div>
    <h1 id="title">Քեզ բան են ուղարկել</h1>
    <div class="muted" id="meta"></div>
    <div id="body"></div>
    <a class="button" id="open" href="#">Բացել «Դասացուցակ» հավելվածում</a>
    <a class="button secondary" id="store" href="${APP_STORE_URL}" ${APP_STORE_URL ? "" : "hidden"}>Ներբեռնել App Store-ից</a>
  </div>
</main>
<script>
(async () => {
  const payload = location.hash.slice(1);
  document.getElementById("open").href = "dasacucak://s#" + payload;
  const $ = (id) => document.getElementById(id);
  const el = (tag, text) => { const e = document.createElement(tag); e.textContent = text; return e; };
  const day = (iso) => new Date(iso).toLocaleDateString("hy-AM", { weekday: "short", day: "numeric", month: "short" });
  try {
    const bytes = Uint8Array.from(atob(payload.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
    const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("deflate-raw"));
    const pkg = JSON.parse(await new Response(stream).text());
    const c = pkg.content || {};
    $("meta").textContent = pkg.sender ? "Ուղարկեց՝ " + pkg.sender : "";
    const body = $("body");
    const lessons = (entries) => {
      const ul = document.createElement("ul");
      entries.sort((a, b) => a.weekday - b.weekday || a.period - b.period)
        .forEach((e) => ul.append(el("li", e.period + ". " + e.subject)));
      return ul;
    };
    if (c.task) {
      const t = c.task._0;
      $("title").textContent = "📚 " + (t.subject || "Առաջադրանք");
      body.append(el("pre", t.title + "\\nԺամկետ՝ " + day(t.dueDate)));
    } else if (c.note) {
      const n = c.note._0;
      $("title").textContent = "✏️ " + n.subject + " · " + day(n.day);
      if (n.text) body.append(el("pre", n.text));
    } else if (c.dayLessons) {
      $("title").textContent = "📅 Օրվա դասեր";
      body.append(lessons(c.dayLessons._0.entries));
    } else if (c.timetable) {
      $("title").textContent = "🗓 Դասացուցակ";
      body.append(lessons(c.timetable._0.entries));
    }
  } catch {
    $("body").append(el("p", "Բացիր հղումը iPhone-ում՝ «Դասացուցակ» հավելվածով։"));
  }
})();
</script>
</body>
</html>`;

/** Handles share-link routes; returns true when it answered the request. */
function handleShareLinks(req, res, url) {
  if (req.method !== "GET") return false;
  if (url.pathname === "/.well-known/apple-app-site-association" || url.pathname === "/apple-app-site-association") {
    res.writeHead(200, { "Content-Type": "application/json", "Cache-Control": "public, max-age=3600" });
    res.end(aasa);
    return true;
  }
  if (url.pathname === "/s" || url.pathname.startsWith("/s/")) {
    res.writeHead(200, { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "public, max-age=3600" });
    res.end(page);
    return true;
  }
  return false;
}

module.exports = { handleShareLinks };
