# TrepGuides for Leveling Codex

Leveling routes for WoW Forever, delivered as guide packs for [Leveling Codex](https://www.curseforge.com/wow/addons/leveling-codex). Requires Leveling Codex 0.35.0 or newer, with its **Core** and **Quest Guide** modules turned on.

**Also installs [QuestieDB](https://www.curseforge.com/wow/addons/questiedb)** (by Lawgon), a quest database. The CurseForge app adds it automatically. TrepGuides doesn't include any of its data: an upcoming update will read QuestieDB in your game to recognise more quest items in the bag advice (items quest givers hand you, items that start quests). Everything else works without it.

## Install

**[⬇ Download the latest version](https://github.com/TrepGaming/TrepGuides-LevelingCodex/releases/latest/download/TrepGuides_LevelingCodex.zip)**

1. Download the zip above and unzip it.
2. Copy `LevelingCodex_TrepGuides` into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game. Then open `/codex` → **Quests** → **Routes** → **Special**.

Older versions are under [Releases](https://github.com/TrepGaming/TrepGuides-LevelingCodex/releases). Updating from 2.1 or older: delete the old `LevelingCodex_TrepGuides` folder first. Any guide you were partway through starts over once; your `/tgc` settings are kept.

## Settings: `/tgc`

`/tgc` opens the TrepGuides settings. They're drawn in your Leveling Codex theme: Forever, Codex, or **External skin (Ellesmere UI)**. They follow Codex automatically, including when you switch themes.

**General**
- **Leveling route.** Choose **Dungeon Leveling**, **Speed Leveling**, or **Mage AoE** (Mage AoE only appears for Mages). Only the route you pick is listed in Codex; the others are hidden. Dungeon Quests and Riverglades always show.
  - Mage AoE: Horde AoE starts at 12, and Alliance Night Elf and Skyborne AoE at 10. Those mages keep the starting-zone SpeedRun guides up to that level, and then hand over to the AoE guide for their level.
- **Start the next guide automatically.** When a guide ends, whether you finished it or clicked Next through its last steps, the next one on your route starts by itself. Picking a different guide yourself never triggers it. If the next guide has nothing left for you (you already did it), it is skipped and the one after it starts. `/tgc debug` shows the last few auto-next decisions. `/tgc status` shows your version. At the end of your route (Mount Hyjal, or the last Mage AoE guide) it goes on into the `60Prep` guides: the Blackrock Depths, Dire Maul, Upper Blackrock Spire and Scholomance keys, then the Onyxia attunement, then your Tier 0.5 set. The parts you already did while leveling are passed, and a guide you've finished is skipped. If it needs a higher level, it starts when you reach that level. This applies at once, with no reload.

**Dungeons**
- Tick the dungeons the Dungeon Leveling route should include: their quests and the run itself. If you untick a dungeon, its steps are removed, and the route's replacement steps for skipping it are used instead.

**Bags**
- **Item tooltips.** Hover an item in your bags (any bag addon) to see one word saying what to do with it, colour-coded, with the reason underneath:
  - **KEEP** (green): a quest in your log needs it, or a quest still ahead on your route does. When you have more than the quests need, it says how many are extra and what to do with them.
  - **BANK** (orange): the quest that needs it is more than 3 levels ahead on your route, or it's a dungeon key or boss summon (e.g. Mallet of Zul'Farrak, Scarlet Key, Skeleton Key). Dungeon items say **KEEP** while you're inside that dungeon.
  - **AUCTION** (gold), **VENDOR** (blue), **DISENCHANT** (purple) or **DESTROY** (grey): the best payout. Quest items whose quest is done, or that no quest in your log or on your route uses, say so.
- Under that, one row per value that exists: **Vendor**, **Faction AH**, **Blackwater AH** (each after its cut, 5% and 15%) and **Disenchant**. The row to use is drawn in the verdict's colour.
- **Prices** come from **Goldwright** (each house's own price, and the cut it measured from your sales), **Auctionator** (its scan data) or **TradeSkillMaster**, whichever you have; you can pick one. Without any, only vendor prices are shown. Auctionator keeps one price list for both houses, so with Auctionator TrepGuides files each scan under the house you visited that day: scan at both houses to compare them. Until then both show the same price with each house's cut.
- Disenchanting is only suggested if this character has Enchanting, unless you tick the option for an alt or friend who disenchants for you.
- **Only for items you carry or have in the bank** (on by default): turn it off to see the advice on loot, vendor and link tooltips too.

Route and dungeon changes only apply when Codex reads the guides, which happens when the game loads. When you change one, the **Save** button becomes **Reload**.

Other commands: `/tgc debug`, `/tgc dungeons` (opens the Dungeons tab), `/tgc bags` (opens the Bags tab), `/tgc status`, `/tgc route dungeon|speed|aoe`, `/tgc auto`, `/tgc dungeons list`, `/tgc dungeon <TAG> on|off`.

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

Codex checks your quest history, not which guide you followed. Steps for quests you've already done (on any route, or with no guide at all) are passed automatically, and so are the notes and travel steps before them. Steps that only apply in some cases ("only if you have X", "skip if you finished Y", "skip above level Z") are shown only when they apply, so they don't hold up the guide or its percentage. In the guide list, a guide shows **Complete** when everything in it that applies to you is done, and **Outleveled** once you're past its top level.

## Limits

- Codex tracks progress by quest, not by objective. Trainer, flight, hearthstone and vendor steps are notes you mark done yourself.
- Codex only allows 250 steps per guide, so longer guides are split into parts, e.g. `(1/2)`.
- Auto-next, the step conditions and the Outleveled status use Codex's internal quest engine. If a future Codex update breaks it, the guides still work but won't chain, and `/tgc status` says so.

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
