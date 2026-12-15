# Fillion

Roblox football trivia game. Name players who fit each clue across 7-question rounds. Top the table to win the round's point. Play solo or with friends.

## How a game works

- A **round** is 7 clues, like *"Name a player who has played for Arsenal"*, *"Name a defender from Brazil"* or *"Name a retired international with fewer than 10 goals for their country"*.
- **One answer per clue.** Type a player and lock it in. You have 30 seconds, and the clue ends early as soon as everyone has answered.
- A name we don't recognise, or a surname that fits two players ("Ronaldo" on a Real Madrid clue), doesn't use up your answer: you're asked to try again.
- Then the **trophy cabinet** opens: every answer is revealed and each right answer wins a trophy. The more niche the answer, the bigger the trophy:

  | Trophy | Points |
  | --- | --- |
  | League Two (most common) | 10 |
  | League One | 15 |
  | Championship | 25 |
  | Premier League | 35 |
  | Europa League | 50 |
  | Champions League | 65 |
  | World Cup (rarest) | 80 |

  How niche an answer is comes from the player's fame in the list (1 = household name, 5 = deep cut), how obscure they are next to the other right answers to that clue, and online, whether other players gave the same answer. See `src/server/Game/Rarity.luau`. The trophies are original drawings, not the real ones.
- After every clue a **leaderboard** shows the points so far this round.
- **Online:** whoever is top of the table after clue 7 gets **1 win** (ties all get one). Online rounds start when 2 people are in.
- **Solo:** same clues, just you. Your best round score is kept for the session.
- Answers forgive capital letters, accents (`mbappe` is fine), spaces, a typo or two, and surnames only (`Haaland`).

All the timings and rules live in [`src/shared/Config.luau`](src/shared/Config.luau).

## Progression, ranked and the shop

Everything here is saved between visits (see *Saving progress* below). Numbers live in [`src/shared/Progression/Settings.luau`](src/shared/Progression/Settings.luau).

- **XP and levels.** Every round earns XP: more for right answers, more again for rarer trophies, plus a bonus for winning. Levels unlock titles, kits, celebrations, answer effects and cabinet skins (`Catalog.luau`, `level = n`). A round only counts if you got at least one answer right, so nobody can farm XP by standing still.
- **Coins.** Earned from every round, spent on cosmetics and helpers in the shop.
- **Daily 7.** Seven clues, the same for everyone that day (UTC), one try each, no helpers. Finishing it keeps your **streak** going: longer streaks pay more coins, and every 7th day gives a free hint. There's a Daily 7 leaderboard too.
- **Playtime rewards.** The more minutes you play today, the more you unlock: coins, Golden Answers, hints, backgrounds, Snowfall, fonts and titles (13 steps, from 5 minutes to 3 hours, in `Playtime.luau`). Only active minutes count (you answered or pressed something in the last 3 minutes), they're saved, and they reset at midnight UTC. The lobby shows how long until the next one.
- **Leaving reminder.** Roblox doesn't let any game stop a player closing it or show anything after they quit. The usual way out is the Roblox menu, so when a player opens it we show a Roblox notification ("2 more min of play unlocks Snowfall") and a "So close!" banner in the game.
- **Daily challenges.** Three small goals a day ("Get 10 answers right"), paid out automatically.
- **Themed weekly events.** One runs every week (World Cup Week, Derby Day, Golden Boot Week, Around the World, Legends Week, Positions Week). Its clue types come up more often, XP is boosted, and finishing 10 rounds that week wins a **limited title**. Edit them in `Calendar.luau`.
- **Leaderboards.** This week's points, today's Daily 7 and ranked rating, each **global** or **friends**. Weekly boards reset Monday 00:00 UTC.
- **Ranked.** Opens at level 5. Online rounds where your rating moves (Elo, like chess), with divisions named after the trophy tiers, from Sunday League to World Cup. No hints or skips. Leaving a round early costs rating. Off in private servers. Ratings ease halfway back to 1000 each season.
- **Season pass.** 8-week seasons with 30 tiers. All XP counts. Every tier has a free reward; the premium track (bought with Robux) adds more, including exclusive cosmetics.
- **Cosmetics.** Titles, kits (your name colour in matches), celebrations (when you win), answer effects (when you lock in), trophy cabinet skins, backgrounds (the stadium's colour grade), weather (snow, leaves, confetti falling over the screen) and fonts (every screen). Equip them in the Hub's **Locker**.
- **Helpers.** A **hint** (position, nation and first letter of a right answer; solo and online), a **skip** (a new clue; solo only) and a **Golden Answer** (locks in the rarest right answer for you, so a big trophy; solo and online), each once per round. Never in Ranked or the Daily 7.
- **Referee whistle** when each clue appears. It's made from a built-in Roblox sound so there's nothing to license; to use a real whistle recording, set `WHISTLE_SOUND_ID` in `Config.luau` (instructions there).
- **Game passes.** VIP (gold title, +10% XP, a free hint a day), Double Coins. Extra Stadium Space is ready but hidden until stadiums support it.
- **Stadium visits.** Leaderboard rows get a **Visit** button once personal stadiums are plugged in (`src/server/Progression/StadiumBridge.luau`).

In the lobby, your level, coins and streak are top right, with the **HUB** button. The Daily 7, Ranked and Shop buttons sit under the two play cards.

### Saving progress

Progress is saved in a DataStore named `FillionProfile_v1`. The save code (`Profiles.luau`) locks each save to one server at a time so joining a new server can't roll you back, retries when Roblox's DataStores hiccup, autosaves every minute, and saves everyone when a server shuts down.

**To test saving in Studio:** publish the place once, then *Home → Game Settings → Security → Enable Studio Access to API Services*. Without it the game still runs, but progress resets each test and the Output says so.

### Selling things for Robux

All Robux ids in `Settings.luau` and `Catalog.luau` are **0** for now. While an id is 0 the shop shows "Not on sale yet" and nothing can be bought. To put something on sale:

1. Publish the game, then open it on the [Creator Dashboard](https://create.roblox.com/dashboard/creations).
2. **Game passes** (bought once): under *Monetization → Passes*, create one each for VIP, Double Coins (and later Extra Stadium Space), set it on sale with a price, and copy its **ID** into `PASSES` in `Settings.luau`. Roblox's guide: [Passes](https://create.roblox.com/docs/production/monetization/passes).
3. **Developer products** (bought again and again): under *Monetization → Developer Products*, create one for each coin pack, the hint and skip packs and the season pass premium, and copy each **ID** into `PRODUCTS` in `Settings.luau`. The Robux cosmetics (Galaxy Kit, Ticker Tape, Lightning, Neon Arcade, Roof Fireworks) are developer products too: put their ids in `productId` in `Catalog.luau`. Roblox's guide: [Developer Products](https://create.roblox.com/docs/production/monetization/developer-products).
4. **Private servers** aren't a pass: switch them on and set a monthly price in the dashboard. Roblox's guide: [Private servers](https://create.roblox.com/docs/production/monetization/private-servers).
5. Save, sync, publish. Test purchases in Studio are free and don't charge you.

Prices in the files are only suggestions shown until the id is set; the real price is whatever you set on the dashboard. Purchases are handled on the server (`Shop.luau`): each one is granted once, saved straight away, and only then confirmed to Roblox, so nobody loses or double-gets a purchase.

---

## Getting it into Roblox Studio (beginner steps)

**Just want to try it?** Open a ready-built `Fillion.rbxlx` place file in Studio and press Play. You can make one yourself with `rojo build -o Fillion.rbxlx` once Rojo is installed (Step 1). Edits made that way don't flow back here, so use the steps below for real work.

The code lives here as normal files. **Rojo** is a small tool that copies those files into Roblox Studio and keeps them in sync while you edit. You set it up once.

### Step 1: install the tools (once)

1. Install **Roblox Studio** (you have this) and sign in.
2. Install **Visual Studio Code** from https://code.visualstudio.com (a free code editor).
3. Get this code onto your computer. The easiest way is **GitHub Desktop** (https://desktop.github.com): sign in, choose *File → Clone repository*, pick `jnbs17/fillion`, and remember the folder it saves to.
4. Install **Rokit**, which installs Rojo for you:
   - **Windows:** go to https://github.com/rojo-rbx/rokit/releases, download the file ending in `windows-x86_64.zip`, unzip it and double-click `rokit.exe`. It installs itself. Close and reopen any terminal windows afterwards.
   - **Mac:** open the Terminal app and paste:
     `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
5. In VS Code, open the `fillion` folder (*File → Open Folder*). Open a terminal inside VS Code (*Terminal → New Terminal*) and run these two lines:

   ```
   rokit install
   rojo plugin install
   ```

   The first installs Rojo 7.7.1 (the version in `rokit.toml`). The second adds the Rojo button to Roblox Studio.

### Step 2: sync the game into Studio (every time you work on it)

1. In the VS Code terminal run:

   ```
   rojo serve
   ```

   Leave it running. It says it is listening on port 34872.
2. Open Roblox Studio and create a new **Baseplate** place (or open your saved Fillion place).
3. Go to the **Plugins** tab, click **Rojo**, then **Connect**. Your scripts appear in Studio under `ServerScriptService → Server`, `ReplicatedStorage → Shared` and `StarterPlayer → StarterPlayerScripts → Client`.
4. Now every time you save a file in VS Code, Studio updates by itself.

> Tip: edit the code in VS Code, not in Studio. Changes made in Studio get overwritten by Rojo.

### Step 3: play-test

- **Solo:** press **Play** (F5). You see the lobby; click **PLAY SOLO**.
- **Online with 2 players:** go to the **Test** tab, set *Clients and Servers* to **2 Players**, then click **Start**. Two game windows open: click **PLAY ONLINE** in both. Close them with **Cleanup** when done.
- The **Output** window (*View → Output*) should say `[Fillion] 162 players loaded`. Errors show up there in red.

### Step 4: publish

When you are happy: *File → Publish to Roblox*, give it a name, and set it to public in the Creator Dashboard when you want others to play.

---

## What's where

```
default.project.json        tells Rojo where each folder goes in Studio
src/shared/                 ReplicatedStorage.Shared (server and screens)
    Config.luau             timings and rules: change numbers here
    Types.luau              shapes of the messages the server sends
src/server/                 ServerScriptService.Server (players can't see this)
    Main.server.luau        start-up, matches, checks every player message
    Net.luau                RemoteEvents + anti-spam limiter
    World.luau              the floodlit stadium in the background
    Data/Players.luau       hand-written players (add or fix players here); joins all the data
    Data/WikidataPlayers*.luau  ~4,750 more players, generated from Wikidata
    Data/Clubs.luau         which country each club plays in (generated)
    Data/CustomClues.luau   hand-made clues with their full answer lists (add your own)
    Data/SeasonStats.luau   this season's goals and clean sheets, a dated snapshot
    Data/SeasonRatings.luau this season's average ratings, typed in by hand (off by default)
    Game/AnswerMatcher.luau matching typed answers to players
    Game/QuestionBank.luau  making the clues
    Game/Rarity.luau        how niche an answer is (which trophy it wins)
    Game/Match.luau         rounds, scoring, solo, online, ranked and the Daily 7
    Progression/            XP, streaks, ranked, events, season pass, shop
        Service.luau        the rules: rewards, buying, equipping, claiming
        Profiles.luau       safe saving (session lock, retries, autosave)
        Leaderboards.luau   weekly, Daily 7 and ranked, global and friends
        Shop.luau           Robux purchases (ProcessReceipt)
        Passes.luau         game pass ownership
        StadiumBridge.luau  where personal stadiums plug in
src/shared/Progression/     progression settings anyone can read
    Settings.luau           XP, coins, streak rewards, Robux ids and prices
    Catalog.luau            every cosmetic and how to get it
    Calendar.luau           days, weeks, seasons and the weekly events
    Levels.luau, Ranked.luau, Challenges.luau, SeasonPass.luau
src/client/                 StarterPlayerScripts.Client
    Main.client.luau        wires the screens to the server, camera
    Kit.luau                colours, fonts, buttons, animations, sounds
    Lobby.luau              the title screen
    Hud.luau                clue card, player strip, countdown, podium
    Cabinet.luau            the trophy cabinet reveal after each clue
    Trophy.luau             draws the seven trophies (grander each tier)
    Standings.luau          the leaderboard after each clue
    Progression/Hub.luau    the Hub: profile, daily, ranked, boards, shop, pass, locker
    Progression/Controller.luau  lobby bar, helpers, toasts, cosmetic effects
tests/run.luau              tests for the matcher, data and clues
tests/progression.luau      tests for levels, ranked, events, season pass
tools/wikidata/             scripts that rebuild the generated data files
```

**Server-authoritative:** the answers never leave the server. A player's screen only sends what they typed; the server decides if it is right, keeps the score, and only tells screens what to show. Messages from players are type-checked and rate-limited.

## The player list

About **4,900 players**: 162 hand-written in `Players.luau`, plus about 4,750 generated from [Wikidata](https://www.wikidata.org) (free to reuse, CC0) on 2026-12-15. That covers legends back to the 1950s, every well-known player from the big leagues, and the current squads of all 20 Premier League clubs plus Real Madrid, Barcelona, Atlético, Bayern, Dortmund, Leverkusen, PSG, Inter, Milan, Juventus and Napoli.

- **Hand-written players win.** If a generated player is wrong, copy them into `Players.luau` and fix them there. The generated copy is skipped automatically next time the data is rebuilt.
- **Clubs** are clubs a player has *played for*, loans included, without youth and B teams. That never stops being true. Moves after the data date may be missing. Wikidata is good for well-known players and patchier for obscure ones (a spot check found 11 of 12 random players exactly right; one lower-league striker had a missing and a wrong club).
- **Goal and cap numbers** are only stored for players whose **international career is over**, and only when two sources agree: Wikidata and Wikipedia's list of that country's internationals. Wikidata on its own was wrong about 1 time in 20, so about 660 generated players have numbers and the rest don't.
- **Fame** (1 to 5, which sets trophy rarity) for generated players comes from how many Wikipedia languages have an article on them. Players who never played in a big league count as one step less known.
- A club, nation or country only gets its own clue when at least 6 (10 for countries) of its players are reasonably well known (fame 1–3). That keeps out clues like "played for Kyoto Sanga" that only a few fans could answer.
- A player who isn't in the list is rejected with "Not in our player list", even if they'd fit.

### Clue types

| Category | Example |
|---|---|
| CLUBS | Name a player who has played for Arsenal / from France who has played for Arsenal |
| CAREER PATHS | Played for both Chelsea and Real Madrid · a one-club player |
| LEAGUES | Played club football in Italy · a Brazilian who played in England · played in both Spain and Italy |
| ERAS | Born in the 1970s · born in the 1990s and played for Arsenal · from Italy, born before 1970 |
| NATIONS / POSITIONS | From Brazil · a goalkeeper from Spain · a defender who has played for Milan |
| STATS | Retired internationals by goals or caps (overall or for one country) |
| HONOURS | Ballon d'Or, World Cup winners, plus the lists in `CustomClues.luau` (Golden Boot, PFA Player of the Year, World Cup top scorers, European Golden Shoe) |
| THIS SEASON | 8+ Premier League goals this season (as of 14 Dec) · 5+ clean sheets · average rating 7.4+ (off until checked) |

### Adding your own questions

Open `src/server/Data/CustomClues.luau`, copy a block, change the question, and list **every** right answer (a missing answer is marked wrong). Names must match the player lists exactly; the tests tell you if one doesn't. Add the source and date you checked.

### Refreshing the data

You need Python 3. From the repo folder:

```
python3 tools/wikidata/build_season.py "2026–27 Premier League"   # this season's goals and clean sheets (1 minute)
python3 tools/wikidata/build_players.py fetch                      # re-download all players (about 40 minutes)
python3 tools/wikidata/build_players.py fetch-extra                # current squads + tools/wikidata/extra_titles.txt
python3 tools/wikidata/build_players.py fetch-caps                 # caps and goals from Wikipedia's country lists
python3 tools/wikidata/build_players.py build                      # write the Luau files
luau tests/run.luau
```

Refresh the season snapshot every week or two; the clues show its date so they are never silently out of date. Its tables list every player above some number (for example every player with 6+ goals), and the game only asks from that number up, so a right answer is never missing. If it finds players who aren't in the list yet, it adds them to `extra_titles.txt`: run `fetch-extra` and `build` after it. To always include someone, add their English Wikipedia article title to `extra_titles.txt`. To include another club's current squad, add it to `current_clubs.txt`.

**Ratings:** `SeasonRatings.luau` holds average ratings typed in by hand, and rating clues are off (`useRatings = false`). The draft numbers there come from a site that doesn't say which ratings provider it uses, so check them against Sofascore or FotMob first. Ratings are those companies' own data, so if the game grows, ask before using a lot of them.

## Running the tests

The tests check the matcher, the player lists (every club has a country, no club is spelled two ways, every custom answer exists), every clue type and 200 sample rounds without opening Studio. You need the `luau` command-line tool (from https://github.com/luau-lang/luau/releases, or `rokit add luau-lang/luau`), then:

```
luau tests/run.luau
luau tests/progression.luau
```
