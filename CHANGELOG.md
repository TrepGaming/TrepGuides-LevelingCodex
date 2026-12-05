**Before you update: what's different for you**
- **You need Leveling Codex 0.37.0 or newer.** With an older Leveling Codex, no TrepGuides guides load at all; `/tgc status` and the About tab say to update it. If you use the CurseForge app, update Leveling Codex along with TrepGuides.
- **The guides have moved** to `/codex` > Quests > **Packs** (no longer Routes > Special). Each TrepGuides list (for example *TrepGuides SpeedRun (H)*, *TrepGuides Level 60 Prep*) has its own card there.
- **Leveling Codex's own settings now decide the automation** in TrepGuides guides, the same as on Codex's own route. They're in Leveling Codex's Settings > Questing: "Auto-accept the current guide quest", "Auto-turn in the current guide quest" and "Auto-fly: take the guide's flights and binds". Auto-fly is off unless you've turned it on. "Skip hearthstone binding steps" there now also hides TrepGuides' set-hearthstone steps.
- **Your hold key (Shift by default) now only stops accepting and turning in.** To stop Codex taking a flight or picking "Make this inn your home", hold **Alt**: Alt always stops all of Codex's automation.
- **"Start the next guide automatically" needs a reload** when you turn it on or off. The Save button becomes Reload, and `/tgc auto` says so.
- **You may need to pick your guide again once.** If you were partway through Mount Hyjal, or one of the last guides of the Dungeon Leveling or Alliance SpeedRun list (from 55-56 on), Codex may go back to its own route the first time you log in after updating. Open Quests > Packs and start the guide again; the steps you already did pass by themselves.
- **Fly steps wait until you know the flight path.** At the flight master, a "Fly to ..." step stays until you've learned the destination's flight path, as Codex's own Fly steps do.
- Installing by hand over an older version: you can delete `AutoNext.lua` and `AutoQuest.lua` from the folder. They're no longer used or loaded. (The CurseForge app replaces the folder for you.)

**What's new**
- TrepGuides now uses Leveling Codex's Guide Pack API 2, so Leveling Codex runs TrepGuides guides the way it runs its own. Its step window, arrow, quest automation, flights, hearthstone steps and next-guide hand-off all work in them directly. Each TrepGuides list in Packs shows TrepGuides as the author and this version.
- **Flights are real flight steps.** "Fly to ..." steps point the arrow at the flight master where you land, and pass by themselves when you get there. With Auto-fly on, Codex takes the guide's flight at the flight master. About 575 steps.
- **New flight paths** are Codex flight path steps: they pass by themselves once you know that flight path. About 190 steps.
- **Setting your hearthstone** is a Codex hearthstone step for that town: it passes once your hearthstone is set there. With Auto-fly on, Codex picks "Make this inn your home" at that inn; the confirmation is still yours. About 200 steps. In a few towns Codex doesn't know by name (for example Brill, Kharanos, Tarren Mill, Darnassus, Undercity), the step stays a plain step that passes once your hearthstone is set (with "Pass steps the game shows are done" on).
- **Using your hearthstone** is a Codex hearthstone step: the arrow points at the inn you bound earlier on the route, the step window shows a Hearthstone button, and the step passes when you arrive. Where the route never set your hearthstone in that town, it passes as soon as you use your hearthstone (with "Pass steps the game shows are done" on). About 195 steps.
- **"Grind until level N" steps** are Codex level steps: they show your progress and pass when you reach the level. Steps that ask for part of a level (a level plus or minus some XP) still pass by themselves with "Pass steps the game shows are done".
- **Abandon steps** are one step per quest and pass as soon as that quest is no longer in your quest log, including when you never had it. Before, one step listed several quests.
- **Auto-accept and auto turn-in are done by Leveling Codex**: only the step's quest, never in combat, and a reward choice or a cost is left to you. When one NPC or wanted board has several quests for the guide in a row, TrepGuides keeps going through them one after another, as in 2.7.3.
- **The next guide is started by Leveling Codex.** When a guide ends (finished, or Next clicked past its last step), Codex starts the next guide on your route, passes over one with nothing left for you, and if it needs a higher level, says so in chat and starts it when you get there. The order is the same as before: each route in level order, the Mage AoE hand-offs, and at the end of the route the Level 60 Prep guides (Blackrock Depths, Dire Maul, Upper Blackrock Spire and Scholomance keys, Onyxia, then the Tier 0.5 set).
- The Level 60 Prep guides also appear in Leveling Codex's **Max Level Prep**.
- **Every guide shows its real level range** in Codex's guide list, so Complete and Outleveled are right for each guide.
- **No guide is split into parts any more:** Mount Hyjal is one guide again instead of `(1/2)` and `(2/2)`.
- `/tgc debug` shows the guide you're on and the guide that comes after it, then the steps that passed by themselves.

**Unchanged**
- Bag advice works as before: the KEEP / BANK / AUCTION / VENDOR / DISENCHANT / DESTROY tooltips, your route's quests and bank stops, dungeon keys, prices, and QuestieDB for the quest items the guides don't name.
- "Pass steps the game shows are done" works as before for destroying, banking or taking out items, collecting or buying items, training spells, equipping an item, a death skip and reaching a zone.
- Your route, dungeon picks and other `/tgc` settings are kept.
