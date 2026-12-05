# TrepGuides for Leveling Codex

Leveling routes for WoW Forever, delivered as guide packs for [Leveling Codex](https://www.curseforge.com/wow/addons/leveling-codex). Requires Leveling Codex **0.37.0 or newer**, with its **Core** and **Quest Guide** modules turned on. TrepGuides uses Codex's Guide Pack API 2, so Leveling Codex runs the guides itself: its step window, arrow, quest automation, flights and hearthstone steps, and the hand-off to the next guide.

**Also installs [QuestieDB](https://www.curseforge.com/wow/addons/questiedb)** (by Lawgon), a quest database. The CurseForge app adds it automatically. TrepGuides doesn't include any of its data: it reads QuestieDB in your game so the bag advice recognises more quest items (items quest givers hand you, items that start quests). Everything else works without it.

## Install

**[⬇ Download the latest version](https://github.com/TrepGaming/TrepGuides-LevelingCodex/releases/latest/download/TrepGuides_LevelingCodex.zip)**

1. Download the zip above and unzip it.
2. Copy `LevelingCodex_TrepGuides` into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game. Then open `/codex` → **Quests** → **Packs**: each TrepGuides list (for example *TrepGuides SpeedRun (H)*) has its own card there.

Older versions are under [Releases](https://github.com/TrepGaming/TrepGuides-LevelingCodex/releases). Updating from 2.1 or older: delete the old `LevelingCodex_TrepGuides` folder first. Any guide you were partway through starts over once; your `/tgc` settings are kept.

## Settings: `/tgc`

`/tgc` opens the TrepGuides settings. They're drawn in your Leveling Codex theme: Forever, Codex, or **External skin (Ellesmere UI)**. They follow Codex automatically, including when you switch themes.

**General**
- **Leveling route.** Choose **Dungeon Leveling**, **Speed Leveling**, or **Mage AoE** (Mage AoE only appears for Mages). Only the route you pick is listed in Codex; the others are hidden. Dungeon Quests and Riverglades always show.
  - Mage AoE: Horde AoE starts at 12, and Alliance Night Elf and Skyborne AoE at 10. Those mages keep the starting-zone SpeedRun guides up to that level, and then hand over to the AoE guide for their level.
- **Start the next guide automatically.** When a guide ends, whether you finished it or clicked Next through its last steps, Leveling Codex starts the next one on your route. Picking a different guide yourself never triggers it. If the next guide has nothing left for you (you already did it), it is passed over and the one after it starts. If it needs a higher level, Codex says so and starts it when you reach that level. At the end of your route (Mount Hyjal, or the last Mage AoE guide) it goes on into the `60Prep` guides: the Blackrock Depths, Dire Maul, Upper Blackrock Spire and Scholomance keys, then the Onyxia attunement, then your Tier 0.5 set. Turning this on or off needs a reload (the **Save** button becomes **Reload**). `/tgc debug` shows the guide you're on and the guide that comes after it.
- **Pass steps the game shows are done.** Leveling Codex already moves on by itself from flights, flight paths, setting and using your hearthstone, level-up and abandon steps. This option does the same for the steps Codex leaves to Next: destroying, banking or taking out items, collecting or buying items, training spells, reaching a level partway through, equipping an item, a death skip, reaching a zone, and the few flight and hearthstone steps for places Codex doesn't know by name. Also `/tgc steps`.
- **Hold to skip auto-accept and turn-in.** Leveling Codex accepts and turns in the guide's quests, takes its flights and sets your hearthstone, following its own settings (Auto-accept, Auto turn-in, Auto-fly). In TrepGuides guides, holding the key you pick here (**Shift**, Ctrl or Alt) stops the accepting and turning in for a moment. **Alt** always stops all of Codex's automation, flights and binds included. When one NPC or wanted board has several quests for the guide in a row, TrepGuides keeps going through them one after another.

**Dungeons**
- Tick the dungeons the Dungeon Leveling route should include: their quests and the run itself. If you untick a dungeon, its steps are removed, and the route's replacement steps for skipping it are used instead.

**Bags**
- **Item tooltips.** Hover an item in your bags (any bag addon) to see one word saying what to do with it, colour-coded, with the reason underneath:
  - **KEEP** (green): a quest in your log needs it, or a quest still ahead on your route does. When you have more than the quests need, it says how many are extra and what to do with them.
  - **BANK** (orange): the quest that needs it is more than 3 levels ahead on your route, or it's a dungeon key or boss summon (e.g. Mallet of Zul'Farrak, Scarlet Key, Skeleton Key). Dungeon items say **KEEP** while you're inside that dungeon.
  - **AUCTION** (gold), **VENDOR** (blue), **DISENCHANT** (purple) or **DESTROY** (grey): the best payout. Quest items whose quest is done, or that no quest in your log or on your route uses, say so.
- Under that, one row per value that exists: **Vendor**, **Faction AH**, **Blackwater AH** (each after its cut, 5% and 15%) and **Disenchant**. The row to use is drawn in the verdict's colour.
- **Prices** come from **Goldwright** (each house's own price, and the cut it measured from your sales), **Auctionator** (its scan data) or **TradeSkillMaster**, whichever you have; you can pick one. Without any, only vendor prices are shown. Auctionator keeps one price list for both houses, so with Auctionator TrepGuides files each scan under the house you visited that day: scan at both houses to compare them. Until then both show the same price with each house's cut.
- Disenchanting is only suggested if this character has Enchanting, unless you tick the option for an alt or friend who disenchants for you. That option only covers items you can hand over (Bind on Equip, or bound to your account); a soulbound item is only suggested for disenchanting on a character with Enchanting.
- **Only for items you carry or have in the bank** (on by default): turn it off to see the advice on loot, vendor and link tooltips too.

Route, dungeon and next-guide changes only apply when Codex reads the guides, which happens when the game loads. When you change one, the **Save** button becomes **Reload**.

Other commands: `/tgc debug`, `/tgc steps`, `/tgc dungeons` (opens the Dungeons tab), `/tgc bags` (opens the Bags tab), `/tgc status`, `/tgc route dungeon|speed|aoe`, `/tgc auto`, `/tgc dungeons list`, `/tgc dungeon <TAG> on|off`.

## Guide names

Guides are named `<type> - <levels> - <zone(s)>`:

| Prefix | Meaning |
|---|---|
| `DungLeveling` | Leveling route that includes dungeons |
| `SpeedRun` | Fastest leveling route, no dungeons |
| `MageAoE` | Mage AoE routes |
| `DungQuests` | One dungeon's quests |
| `Riverglades` | The standalone Riverglades guides |
| `60Prep` | Level 60 prep: the Onyxia attunement, dungeon keys, and your class's Tier 0.5 set quests (other raid attunements come once those raids are in Forever) |

The starting zones appear in both lists, as `SpeedRun - 1-6 - Durotar` and `DungLeveling - 1-6 - Durotar`, so each route reads top to bottom on its own. The two copies have the same steps.

## Class quests

Class quests are steps inside the zone guides that are marked for one class. When the game loads, the pack keeps your class's quests and trainer visits and leaves out the other classes'. For example, a Shaman gets Call of Earth and Call of Fire, and a Warrior never sees them. Class-only guides work the same way: the Mage AoE routes only appear for Mages, and the Hunter Wetlands guide only for Hunters.

## Progress and status

Codex checks your quest history, not which guide you followed. Each guide has its real level range, so the guide list shows the right levels, and the level 60 prep guides also appear in Codex's **Max Level Prep**. Steps for quests you've already done (on any route, or with no guide at all) are passed automatically, and so are the notes and travel steps before them. Steps that only apply in some cases ("only if you have X", "skip if you finished Y", "skip above level Z") are shown only when they apply, so they don't hold up the guide or its percentage. In the guide list, a guide shows **Complete** when everything in it that applies to you is done, and **Outleveled** once you're past its top level.

## Limits

- Codex tracks progress by quest, not by objective. Flights, flight paths, hearthstone, level-up and abandon steps finish by themselves; the other non-quest steps finish by themselves with **Pass steps the game shows are done**, or with Next.
- A guide can have up to 1,000 steps and a list up to 200 guides, so no guide is split into parts any more.
- A few extras use Codex's internals: the links from one TrepGuides list to another (a route's end into `60Prep`, the Mage AoE hand-offs), the steps that pass by themselves, and the TrepGuides hold key. If a future Codex update changes them, the guides still load and work; only those extras stop, and `/tgc debug` shows what's missing.

## Version numbers

Versions read `major.minor.patch`, for example 2.5.1:

- **patch** (2.5.0 to 2.5.1): small fixes and tweaks
- **minor** (2.5 to 2.6): a notable new feature or change
- **major** (2 to 3): a big change, such as a new guide source or a change that resets your settings

`/tgc status` shows the version you have, in chat and on the About tab. What changed in each version is in [HISTORY.md](HISTORY.md); [CHANGELOG.md](CHANGELOG.md) holds the newest version's changes.

## Credits and license

The leveling routes are adapted from community leveling guides released under the
[Creative Commons Attribution-NonCommercial-ShareAlike 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) license.
See [NOTICE](NOTICE). This addon is shared under the same license: free to use, change and
share, with credit, not for commercial use, and under the same terms.
