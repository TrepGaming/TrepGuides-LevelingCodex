# TrepGuides for Leveling Codex

**Complete 1–60 leveling routes for WoW Forever, running inside [Leveling Codex](https://www.curseforge.com/wow/addons/leveling-codex).**

Pick a route, and Leveling Codex walks you through it step by step with its step window, arrow and map pins. It accepts and turns in quests, takes your flights, and starts the next guide when you finish one. When you hit 60, the route carries straight on into your dungeon keys, the Onyxia attunement and your Tier 0.5 set.

TrepGuides also tells you what to do with every item in your bags: keep it, bank it, sell it, disenchant it or throw it away.

---

## Features

- **Three leveling routes:** Dungeon Leveling, Speed Leveling and, for Mages, AoE grinding. Every race and class is covered, Skyborne included, for both factions.
- **Hands-free questing:** Leveling Codex accepts and turns in the guide's quests, flies you to the next stop, and sets your hearthstone, following your own Codex settings.
- **Steps that finish themselves:** flights, hearthstone, level-ups, training, buying, banking, equipping and more move on as soon as the game shows they're done. No clicking Next.
- **One guide after another:** when a guide ends, the next one on your route starts. Guides you've already done are skipped.
- **Level 60 prep:** dungeon keys (Blackrock Depths, Dire Maul, Upper Blackrock Spire, Scholomance), the Onyxia attunement and your class's Tier 0.5 set quests.
- **Your class only:** class quests and trainer visits show for your class and stay hidden for everyone else.
- **Choose your dungeons:** the Dungeon Leveling route includes only the dungeons you tick.
- **Bag advice on every item tooltip:** one colour-coded word with the reason and the prices behind it.

---

## Getting started

1. **Install** TrepGuides with the CurseForge app. It brings [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) along automatically.
2. **Check your Leveling Codex** is version **0.37.0 or newer**, with its **Core** and **Quest Guide** modules turned on.
3. **Log in**, type `/tgc` and pick your leveling route.
4. **Open** `/codex` → **Quests** → **Packs** and start the guide for your level.

From there, the guides carry you to 60.

> **Tip:** to let Leveling Codex accept, turn in and fly for you, turn these on in Leveling Codex's **Settings → Questing**: *Auto-accept the current guide quest*, *Auto-turn in the current guide quest* and *Auto-fly: take the guide's flights and binds*.

**Installing by hand?** [Download the latest zip](https://github.com/TrepGaming/TrepGuides-LevelingCodex/releases/latest/download/TrepGuides_LevelingCodex.zip), unzip it, and copy the `LevelingCodex_TrepGuides` folder into `World of Warcraft\_forever_\Interface\AddOns\`. Install QuestieDB the same way, then restart the game.

---

## The routes

| Route | What it is |
|---|---|
| **Dungeon Leveling** | Questing routes that include dungeons and their quests |
| **Speed Leveling** | The fastest questing routes, no dungeons |
| **Mage AoE** | AoE grinding routes, for Mages only |

Only the route you pick shows up in Leveling Codex. These lists always show, whatever your route:

- **Dungeon Quests:** every quest for one dungeon, in one guide
- **Riverglades:** the standalone Riverglades guides
- **Level 60 Prep:** keys, attunements and the Tier 0.5 set

**Guide names** read `<type> - <levels> - <zone>`, for example `SpeedRun - 49-50 - Tanaris/Un'Goro`. The prefixes are `DungLeveling`, `SpeedRun`, `MageAoE`, `DungQuests`, `Riverglades` and `60Prep`.

---

## Bag advice

Hover any item in your bags (any bag addon works) and TrepGuides adds one word telling you what to do with it:

| Word | Meaning |
|---|---|
| **KEEP** (green) | A quest in your log or on your route needs it. |
| **BANK** (orange) | A quest more than 3 levels ahead needs it, or it's a dungeon key or boss summon such as the Mallet of Zul'Farrak. Keys say KEEP while you're inside their dungeon. |
| **AUCTION** (gold) | The auction house pays the most. |
| **VENDOR** (blue) | A vendor pays the most. |
| **DISENCHANT** (purple) | The materials are worth the most, and you can disenchant it. |
| **DESTROY** (grey) | It's worth nothing and nothing needs it. |

Under the word you get the reason, plus a row for each price that exists: **Vendor**, **Faction AH**, **Blackwater AH** (each after its 5% or 15% cut) and **Disenchant**. The row to use is drawn in the word's colour.

- **Prices are kept for each auction house.** TrepGuides saves the lowest price it sees at your faction's house and at Blackwater (Gadgetzan, Booty Bay, Everlook), with when it saw it. Every scan or search at the auction house counts, whichever addon makes it: Auctionator's scan, a full scan by any addon, TrepGuides' own **auction scan panel**, or a search in the default auction window. No auction addon is needed.
- **The auction scan panel** opens beside the auction window: a Scan button for the house you're at, and how many prices are saved for each house and when each was last scanned. Close it and it stays closed until you click the **TrepGuides Scan** tab under the auction window.
- **No auction addon?** TrepGuides scans the auction house by itself when you open it (at most once per 15 minutes: the game allows one full scan per 15 minutes per account). You can turn this off.
- **Goldwright** adds its daily prices for every house: for each house, the newer of Goldwright's price and your own is used. With no price for either house, Auctionator's or TradeSkillMaster's single price is shown as "house unknown".
- **Your route's bank stops** count: an item the route banks now and takes out later says so, with the level and guide.
- **Disenchanting** is only suggested when this character has Enchanting. You can switch on suggestions for an alt or a friend who disenchants for you, but those only cover items you can hand over: Bind on Equip, or bound to your account. A soulbound item is only suggested on a character with Enchanting.
- **QuestieDB** lets TrepGuides recognise quest items the guides never name, such as items a quest giver hands you. TrepGuides doesn't copy any of its data; it reads QuestieDB in your game.

---

## Settings: `/tgc`

The settings window follows your Leveling Codex theme: Forever, Codex, or the External skin (Ellesmere UI).

**General**
- **Leveling route:** Dungeon Leveling, Speed Leveling or Mage AoE.
- **Start the next guide automatically:** on by default.
- **Pass steps the game shows are done:** on by default.
- **Hold to skip auto-accept and turn-in:** hold **Shift** (or the key you pick: Ctrl or Alt) to stop Leveling Codex accepting or turning in a quest for a moment. **Alt** always stops all of Codex's automation, flights and hearthstone binds included.

**Dungeons:** tick the dungeons the Dungeon Leveling route should include. Unticked dungeons are left out, and the route takes you around them instead.

**Bags:** turn the advice on or off, show it only for items you own or on every item tooltip, pick what fills in when you haven't scanned a house, show or hide the **TrepGuides Scan** tab on the auction window, scan by itself when no auction addon is loaded, and allow disenchant suggestions for an alt or a friend.

**About:** your version, your Leveling Codex version, and a link for updates.

Route, dungeon and next-guide changes take effect when the game loads the guides, so the **Save** button turns into **Reload** when one needs it.

---

## Commands

| Command | What it does |
|---|---|
| `/tgc` | Open the settings |
| `/tgc status` | Your version, route and setup |
| `/tgc route dungeon` · `speed` · `aoe` | Change your route |
| `/tgc dungeons` | Open the Dungeons tab (`/tgc dungeons list` lists them in chat) |
| `/tgc dungeon <TAG> on` · `off` | Include or leave out one dungeon |
| `/tgc auto` | Turn "start the next guide" on or off |
| `/tgc steps` | Turn "pass steps the game shows are done" on or off |
| `/tgc bags` | Open the Bags tab |
| `/tgc scan` | Full scan of the auction house you're at |
| `/tgc item` | Show what the bag advice knows about the last item you hovered |
| `/tgc debug` | The guide you're on, the guide that comes next, and the steps that passed by themselves |

---

## Good to know

- **Your progress follows your quest history.** Steps for quests you've already done, on any route or with no guide at all, pass by themselves. In Codex's guide list, a guide shows **Complete** when everything in it that applies to you is done, and **Outleveled** once you're past its levels.
- **Steps that don't apply stay hidden.** "Only if you have this quest", "skip if you've done that one" and "skip above level X" steps only show when they apply.
- **A quest item says DESTROY, but you think you need it?** Type `/tgc item` after hovering it. If it says QuestieDB isn't loaded, open the AddOns list at the character select screen and make sure **QuestieDB** is ticked. If you ever switched it off (or switched off Questie along with it), the game keeps it off, even after you reinstall it.
- **Coming from an older version?** TrepGuides 2.8 needs Leveling Codex 0.37.0 or newer. The guides are now under **Quests → Packs**, not Routes → Special.
- **Molten Core, Blackwing Lair and Naxxramas** attunements will be added once those raids open in WoW Forever.

---

## Versions

Version numbers read `major.minor.patch`: patch for small fixes, minor for new features, major for big changes. `/tgc status` shows yours. The [changelog](https://github.com/TrepGaming/TrepGuides-LevelingCodex/blob/main/CHANGELOG.md) lists what's new, and the [full history](https://github.com/TrepGaming/TrepGuides-LevelingCodex/blob/main/HISTORY.md) every version.

## Credits and license

The leveling routes are adapted from community leveling guides released under the [Creative Commons Attribution-NonCommercial-ShareAlike 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) license; see [NOTICE](https://github.com/TrepGaming/TrepGuides-LevelingCodex/blob/main/NOTICE). TrepGuides is shared under the same license: free to use, change and share, with credit, not for commercial use. It isn't affiliated with Leveling Codex.
