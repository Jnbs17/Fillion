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
- Answers forgive capital letters, accents (`mbappe` is fine), spaces and surnames only (`Haaland`).
- **Autocorrect:** misspell a name (`viegil van dilk`) and you get *"Did you mean Virgil van Dijk?"*. Your answer only counts once you press **Confirm**. A surname several players share (`Silva`) shows a choice. Suggestions come from the whole player list, so they never give away whether an answer is right. Settings: `MAX_SUGGESTIONS` and `CONFIRM_EXACT` in `Config.luau`.
- **Music:** upbeat tracks from Roblox's free licensed music library play in a shuffled loop and go quieter while a clue is on screen. The small ♪ button in the bottom-left corner turns it off or on, and the game remembers each player's choice. To change the tracks, swap the IDs in `MUSIC.TRACKS` in `Config.luau` (find new ones in Studio's *Toolbox → Audio*, filtered to music).

All the timings and rules live in [`src/shared/Config.luau`](src/shared/Config.luau).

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

To let the game remember each player's music choice while you test in Studio, turn on *Game Settings → Security → Enable Studio Access to API Services* (this needs the game published once). Without it everything still works; the choice just isn't saved between visits.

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
    PlayerPrefs.luau        saves each player's music on/off choice
    World.luau              the floodlit stadium in the background
    Data/Players.luau       the player list (add players here)
    Game/AnswerMatcher.luau matching typed answers to players
    Game/QuestionBank.luau  making the clues
    Game/Rarity.luau        how niche an answer is (which trophy it wins)
    Game/Match.luau         rounds, scoring, solo and online
src/client/                 StarterPlayerScripts.Client
    Main.client.luau        wires the screens to the server, camera
    Kit.luau                colours, fonts, buttons, animations, sounds
    Lobby.luau              the title screen
    Hud.luau                clue card, player strip, countdown, podium
    Suggest.luau            the autocorrect "Did you mean…?" card
    Music.luau              background music and the ♪ on/off button
    Cabinet.luau            the trophy cabinet reveal after each clue
    Trophy.luau             draws the seven trophies (grander each tier)
    Standings.luau          the leaderboard after each clue
tests/run.luau              tests for the matcher, data and clues
```

**Server-authoritative:** the answers never leave the server. A player's screen only sends what they typed; the server decides if it is right, keeps the score, and only tells screens what to show. Messages from players are type-checked and rate-limited.

## The player list

`src/server/Data/Players.luau` has 162 players: legends and current stars from England, France, Spain, Germany, Italy, Portugal, Argentina, Brazil, the Netherlands, Belgium and more.

- **Source and date:** hand-compiled on 2026-12-15 from Claude's football knowledge (up to mid-2026), with a few retirement figures spot-checked against news reports. It is a starter list, not an official database, so check anything that looks off.
- **Clubs** are clubs a player has *played for*, loans included. That never stops being true, but transfers after the 2025 summer window may be missing.
- **Goal and cap numbers** are only stored for players whose **international career is over**, because those can't change any more. That's why the stat clues say "retired international".
- A clue is only used if at least 3–4 players in the list fit it, and only clubs with 6+ players and countries with 6+ players get their own clues.
- **Fame** (1 to 5) is set for every player in the `FAME` table at the bottom of the file. New players count as 3 unless you add them there.
- A player who isn't in the list is rejected with "Not in our player list", even if they'd fit. The fix is adding more players: copy a line, change it, save.

## Running the tests

The tests check the matcher, the player list and 200 sample rounds without opening Studio. You need the `luau` command-line tool (from https://github.com/luau-lang/luau/releases, or `rokit add luau-lang/luau`), then:

```
luau tests/run.luau
```
