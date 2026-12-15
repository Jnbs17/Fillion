# Launch kit

Everything needed to put Fillion on Roblox and sell its items.

| What | Where |
| --- | --- |
| **Step-by-step: publish, create every game pass and developer product, go public** | [`publish-checklist.md`](publish-checklist.md) |
| Name, description, genre and the order of the pictures | [`store-listing.md`](store-listing.md) |
| Game icon (512×512) | [`images/icon-512.png`](images/icon-512.png) |
| Thumbnails (1920×1080) | [`images/thumb-1-hero.png`](images/thumb-1-hero.png) … [`thumb-5-climb.png`](images/thumb-5-climb.png) |
| Icons for every pass and product (512×512, circle-safe) | [`images/store/`](images/store/) |
| Source of all the pictures | [`art/`](art/) |

## Changing the pictures

All the art is drawn in code in `art/scenes.html` (icon and thumbnails) and `art/items.html` (store icons), using the game's own colours from `src/client/Kit.luau`. There are no photos, crests, real trophies or real players, so there's nothing to license. The fonts (Barlow Condensed and Inter) are free under the SIL Open Font License and are included in `art/fonts/`.

To change some text, edit the HTML, then export again from the repo root:

```
npm i -D playwright && npx playwright install chromium   # once
node launch/art/render.js
```

You can also open `art/scenes.html#hero` (or `#icon`, `#trophies`, `#friends`, `#stadium`, `#climb`) in a browser to preview.
