# Publishing Fillion and putting things on sale: step-by-step checklist

This is for someone doing it for the first time. Tick each box as you go. You'll do everything on the Roblox website and in Roblox Studio yourself, since nobody else can sign in to your account.

**Do this after all the game's pull requests are merged** (core game, stadiums, progression/shop, mobile, tutorial/parties/duels and player data). Several of the files below only exist once those are in.

You need:

- Roblox Studio, signed in to the account (or group) that will own the game.
- The pictures in [`images/`](images/) and the text in [`store-listing.md`](store-listing.md).
- About an hour. The dashboard steps take 2–3 minutes per item, and there are 18 items.

---

## Part 1: Before you publish (10 min)

- [ ] **1. Get the latest code into Studio.** Open the place, start Rojo and connect it (README, *Getting it into Roblox Studio*). Check that the Output shows no red errors when you press Play.
- [ ] **2. Play a full round of each mode**: solo, online with 2 test players (*Test → Clients and Servers → 2 Players → Start*), a party and a duel. Fix anything broken before players see it.
- [ ] **3. Read "Before you go public: the trophy names" at the bottom of this page** and decide what to do about it.

## Part 2: Publish the game (private at first) (10 min)

- [ ] **4.** In Studio: **File → Publish to Roblox**. The *Game details* window opens.
- [ ] **5.** Fill it in from [`store-listing.md`](store-listing.md):
  - Icon: `images/icon-512.png`
  - Thumbnail: `images/thumb-1-hero.png`
  - Name: `Fillion: Football Trivia`
  - Genre **Party & casual**, subgenre **Quiz**
  - Description: copy the whole description block
- [ ] **6.** Click **Save**. The game is now on Roblox, but only you can play it.
- [ ] **7. Turn on saving in Studio:** *Home → Game Settings → Security → Enable Studio Access to API Services → Save.* Without it progress isn't saved when you test.
- [ ] **8. Add the other thumbnails.** Go to the [Creator Dashboard](https://create.roblox.com/dashboard/creations) → click **Fillion** → **Configurations → Places** → click the start place (the one with a star) → **Thumbnails** → *Experience Detail Page* tab. Upload `thumb-2` to `thumb-5` and put them in order 1 to 5. For each one, add alt text (the "Says" column in `store-listing.md`).

## Part 3: Create the game passes (bought once, kept forever)

Do this for **each row** of the table below:

1. Creator Dashboard → **Fillion** → **Monetization → Passes** → **Create pass**.
2. Upload the icon from `images/store/` (the file in the table). Roblox crops it to a circle, and the icons are made for that.
3. Type the **name** and **description** from the table. Pick a category (e.g. *Perks*).
4. Click **Create pass**.
5. Open the pass, go to its **Sales** settings, switch **Item for Sale** on, type the **price** from the table, and save. Use exactly that price (see *Price notes* at the bottom).
6. Back on the Passes list, hover over the pass picture → click **⋯** → **Copy Asset ID**.
7. Paste the number into the file and setting shown in the last column (replacing the `0`). Example: `vip = { id = 0, …` becomes `vip = { id = 1234567890, …`.

| ✓ | Pass name | Icon | Price (Robux) | Description to paste | Put the ID in |
| --- | --- | --- | --- | --- | --- |
| [ ] | VIP | `vip.png` | **199** | Gold VIP title, +10% XP on every round and a free hint every day. | `src/shared/Progression/Settings.luau` → `PASSES` → `vip` → `id` |
| [ ] | Double Coins | `doubleCoins.png` | **249** | Earn twice the coins from every round, forever. | `Settings.luau` → `PASSES` → `doubleCoins` → `id` |
| [ ] | Harbourside Ground | `stadium_harbour.png` | **149** | Unlock Harbourside Ground: a tight, noisy seaside stadium for your trophies. | `src/shared/Stadiums.luau` → `harbour` → `gamePassId` |
| [ ] | Foundry Park | `stadium_foundry.png` | **399** | Unlock Foundry Park: a grand old city ground with a huge single-tier end. | `Stadiums.luau` → `foundry` → `gamePassId` |
| [ ] | Crown Hill Arena | `stadium_crown.png` | **999** | Unlock Crown Hill Arena: a giant three-tier stadium for your trophy collection. | `Stadiums.luau` → `crown` → `gamePassId` |

**Skip for now: Extra Stadium Space** (`extraStadiumSpace`). It's hidden in the game until stadiums support it. Its icon is ready (`extraStadiumSpace.png`, suggested 149 Robux) for when it is.

## Part 4: Create the developer products (can be bought again and again)

Do this for **each row**:

1. Creator Dashboard → **Fillion** → **Monetization → Developer Products** → **Create developer product**.
2. Upload the icon, type the name and description, pick a category.
3. Set the **price** in Robux from the table (use exactly that price) and click **Save Changes**.
4. On the list, hover over it → **⋯** → **Copy Asset ID**.
5. Paste it into the setting in the last column.

**Packs and the season pass**: IDs go in `src/shared/Progression/Settings.luau`, inside `PRODUCTS`:

| ✓ | Product name | Icon | Price | Description to paste | Setting |
| --- | --- | --- | --- | --- | --- |
| [ ] | Bag of coins | `coins_small.png` | **49** | 500 coins to spend in the shop. | `coins_small` → `id` |
| [ ] | Crate of coins | `coins_medium.png` | **129** | 1,500 coins to spend in the shop. | `coins_medium` → `id` |
| [ ] | Vault of coins | `coins_large.png` | **349** | 5,000 coins to spend in the shop. Best value. | `coins_large` → `id` |
| [ ] | 5 hints | `hints_pack.png` | **25** | 5 hints: see the position, nation and first letter of a right answer. | `hints_pack` → `id` |
| [ ] | 5 skips | `skips_pack.png` | **25** | 5 skips: swap a clue for a new one in solo play. | `skips_pack` → `id` |
| [ ] | 3 Golden Answers | `golden_pack.png` | **59** | 3 Golden Answers: lock in the rarest right answer for a big trophy. | `golden_pack` → `id` |
| [ ] | Season pass (premium) | `season_premium.png` | **399** | Unlock this season's premium track: extra rewards and exclusive cosmetics on every tier. | `season_premium` → `id` |

**Robux cosmetics**: IDs go in `src/shared/Progression/Catalog.luau`, in the `productId = 0` of the matching line (search the file for the id in brackets):

| ✓ | Product name | Icon | Price | Description to paste | Line to edit |
| --- | --- | --- | --- | --- | --- |
| [ ] | Galaxy Kit | `kit_galaxy.png` | **99** | A purple galaxy colour for your name in every match. | `kit_galaxy` → `productId` |
| [ ] | Ticker Tape | `cel_ticker.png` | **79** | A ticker-tape "CHAMPIONS!" celebration when you win. | `cel_ticker` → `productId` |
| [ ] | Lightning | `fx_lightning.png` | **79** | A lightning effect every time you lock in an answer. | `fx_lightning` → `productId` |
| [ ] | Neon Arcade | `cab_neon.png` | **99** | A glowing neon skin for your trophy cabinet. | `cab_neon` → `productId` |
| [ ] | Shooting Stars | `wx_stars.png` | **79** | Shooting stars falling across your screen. | `wx_stars` → `productId` |

**Skip for now: Roof Fireworks** (`deco_fireworks`). Stadium decorations stay hidden until `STADIUM_EXTRAS_ENABLED` is turned on in `Settings.luau`. Its icon is ready (`deco_fireworks.png`, suggested 129 Robux).

## Part 5: Private servers (2 min)

- [ ] **9.** Creator Dashboard → **Fillion** → **Audience → Advanced Settings** → *Private Servers* → switch **Allow private servers** on → switch **Requires Robux** on → price **100** → **Save Changes**. No code needed. Roblox Plus members get paid private servers free, and you still earn from the time they play in them. Pick the price carefully: **changing it later cancels everyone's current subscriptions**.

## Part 6: Put the IDs live and test (10 min)

- [ ] **10.** Save the three files (`Settings.luau`, `Catalog.luau`, `Stadiums.luau`) so Rojo syncs them into Studio.
- [ ] **11.** Press **Play**, open the **HUB → Shop**. Every item you set up should show a price instead of *Not on sale yet*, and the stadiums a price instead of *Coming soon*. Buy one of each kind (a pass, a coin pack, a cosmetic). **Purchases in Studio are free test purchases**, so you're not charged. Check that you got the item, then stop and play again to check it was saved.
- [ ] **12.** **File → Publish to Roblox** again.
- [ ] **13.** Commit the three changed files (or send them to me and I'll open a pull request), so the IDs aren't lost.

## Part 7: Go public

- [ ] **14. Account checks.** Roblox needs your account to be at least 2 days old, in good standing, and to have passed an age check (face age estimate or ID). Do it from your Roblox account settings if you haven't.
- [ ] **15.** In Studio, **File → Publish to Roblox**. When Roblox asks if the game has age-restricted content, answer **No**. The game goes public to age-checked players aged 16+.
- [ ] **16. To reach younger players (most of Roblox).** Fillion has nothing age-restricted, so it can go to all ages. That needs: account verification, 2-step verification on, the full **Content Ratings Questionnaire** (Creator Dashboard → Fillion → *Audience*) done so the game gets a Minimal or Mild rating, passing Roblox's review for Kids and Select accounts, and **either** 2 months of Roblox Plus/Premium **or** a refundable 1,000 Robux publishing fee (*Audience → Reach*). You get the fee back once the game keeps 25 highly engaged players for 60 days.
- [ ] **17.** Creator Dashboard → Fillion → **Publish settings → Manage Audience → Manage access** → make sure **Friends** is off on the *Public* tab, so anyone can play.
- [ ] **18. (Optional, a day after going public) Friend-invite rewards.** *Engagement → Referral Rewards* (README, *Friend invites*).

---

## Before you go public: the trophy names

The trophy tiers in the game are called **League Two, League One, Championship, Premier League, Europa League, Champions League and World Cup** (trophies in `src/shared/Config.luau`, and the same names for the Ranked divisions in `src/shared/Progression/Ranked.luau`), and one weekly event is **World Cup Week** (`src/shared/Progression/Calendar.luau`). These are trademarks of the EFL, the Premier League, UEFA and FIFA. Roblox's rules don't allow using other people's trademarks without permission, and these organisations do enforce them. The trophy *drawings* are original, which helps, but the names are the bigger risk, and the stadium PR already avoided real club names for the same reason.

My suggestion is to rename them before launch to something original that still shows the ladder, for example **County Cup → Regional Shield → Second Tier → Top Flight → Continental Shield → Continental Cup → World Crown** (Ranked can keep *Sunday League* as its bottom division, since that's a generic phrase), and rename *World Cup Week* to *International Week*. The launch art already avoids these names, so nothing here needs redoing. Tell me if you want it and I'll make the change in a separate pull request.

Real players' names as *answers* are fine. They're facts, and the game doesn't use their photos or likeness.

## Price notes

The prices are the ones already in the code, checked against what's normal on Roblox:

- **Small packs at 25–59** are impulse buys. A first purchase matters most, so keep one cheap thing in the shop.
- **Coins scale up**: 49 for 500, 129 for 1,500, 349 for 5,000. Bigger packs give more coins per Robux, which is what players expect.
- **VIP 199 and Double Coins 249** sit in the usual 149–299 range for one-off perk passes.
- **Stadiums 149 / 399 / 999** give a cheap entry, a mid option, and one big show-off item.
- **Season pass 399** is a little above many Roblox games' 199–299. If few people buy it in the first season, try **299**.

**Use the same price on the dashboard as in the table.** The shop in the Hub shows the price written in the code (`robux = …` in `Settings.luau` and `Catalog.luau`), not the price on Roblox. Roblox's buy pop-up always charges the dashboard price, so if the two differ, players see one price in the shop and another in the pop-up. To change a price later, change it in both places. Only the stadiums read their price straight from Roblox. Private servers have their own catch (see Part 5).

Roblox's guides: [Passes](https://create.roblox.com/docs/production/monetization/passes) · [Developer products](https://create.roblox.com/docs/production/monetization/developer-products) · [Private servers](https://create.roblox.com/docs/production/monetization/private-servers) · [Publishing and releasing](https://create.roblox.com/docs/production/publishing/publish-games-and-places) · [Icons](https://create.roblox.com/docs/production/publishing/experience-icons) · [Thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails)
