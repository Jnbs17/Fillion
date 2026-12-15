// Exports the icon and thumbnails in scenes.html as PNGs into launch/images/.
// Run from the repo root:  node launch/art/render.js
// Needs Playwright with Chromium (npm i -D playwright && npx playwright install chromium).
const path = require("path");
const { chromium } = require("playwright");

const SCENES = [
  ["icon", 512, 512, "icon-512.png"],
  ["hero", 1920, 1080, "thumb-1-hero.png"],
  ["trophies", 1920, 1080, "thumb-2-trophies.png"],
  ["friends", 1920, 1080, "thumb-3-friends.png"],
  ["stadium", 1920, 1080, "thumb-4-stadium.png"],
  ["climb", 1920, 1080, "thumb-5-climb.png"],
];

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  const url = "file://" + path.join(__dirname, "scenes.html");
  const out = path.join(__dirname, "..", "images");
  for (const [name, w, h, file] of SCENES) {
    await page.setViewportSize({ width: w, height: h });
    await page.goto(`${url}#${name}`);
    await page.evaluate(() => document.fonts.ready);
    await page.locator(`#${name}`).screenshot({ path: path.join(out, file) });
    console.log("wrote", file);
  }
  // store icons (one per game pass / developer product)
  const store = path.join(out, "store");
  require("fs").mkdirSync(store, { recursive: true });
  await page.setViewportSize({ width: 512, height: 512 });
  await page.goto("file://" + path.join(__dirname, "items.html"));
  await page.evaluate(() => document.fonts.ready);
  const keys = await page.evaluate(() => window.ITEM_KEYS);
  for (const key of keys) {
    await page.evaluate(k => { location.hash = k; }, key);
    await page.waitForTimeout(50);
    await page.locator("#card").screenshot({ path: path.join(store, `${key}.png`) });
  }
  console.log("wrote", keys.length, "store icons");
  await browser.close();
})();
