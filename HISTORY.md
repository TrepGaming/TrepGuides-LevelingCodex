# Version history

## 2.13.0
- **New: TrepGuides can set your hearthstone and take the guide's flights by itself**, so you can keep Leveling Codex's own "Auto-fly and bind" setting off. Options in /tgc > General, all on by default:
  - **Set your hearthstone at the guide's inn:** on a Set Hearthstone step, TrepGuides picks the bind option when you talk to that step's innkeeper. You still accept the game's popup yourself.
  - **Take the guide's flights:** on a Fly step, the flight map opens at the flight master; TrepGuides then waits 3 seconds, says where it will fly, and takes that flight. Hold your hold key (Shift by default) or Alt, or close the map, to pick your own flight instead. This still works when Leveling Codex moves on from the Fly step as the map opens.
  - **Also the flight Leveling Codex marks:** on other steps, the flight Leveling Codex lights up on the flight map for your next step is taken the same way, with the same 3-second wait. Turn this off to keep auto-fly to Fly steps only.
- **Your hold key now stops flights.** With Leveling Codex's own "Auto-fly and bind" on, only Alt held flights and binds back, whatever key you'd picked in /tgc. The new options above follow your /tgc hold key. If Leveling Codex's own setting is on, Codex keeps doing flights and binds its own way and the new options do nothing; /tgc > General says so.
- **Fixed: Wild Guardians (Felwood/Winterspring 55-56, Horde) losing the Ragged Owlbeasts.** After the Raging Owlbeasts were done, the step kept pointing at the Raging Owlbeasts' spot while the Ragged Owlbeasts were still 0/15. The quest now has a step for each: Raging Owlbeasts north of Everlook first, then Ragged Owlbeasts west of Everlook, with the waypoint moved to where most of them are. Both steps now also track Are We There, Yeti? under "Along the way", since the yetis that drop Thick Yeti Fur live among both kinds of owlbeast.
- **Mount Hyjal: Deal Dread to Deadwood now tracks Barkbound Blessings under "Along the way".** The Moonveil Moss grows all over the camp where you kill the Deadwood Totemics and Fel-Tenders, so you can pick it up while you're there instead of on the way back.
- **Mount Hyjal: Maerion's Misery and To Outfox a Demon are picked up before the demon camp work starts.** The guide used to start tracking the Defiling Hounds (Siphoned Ephemeral Essence), the Felguard Sentinels, the Horde Flag and the ground loot right at Elaena's camp, before you'd been to Maerion and Renalard, so hounds killed on the way didn't count for Maerion's Felhound Spikes and toolboxes you passed didn't count for To Outfox a Demon. Those quests now only show under "Along the way" once you have all of them. Maerion's Misery is tracked under "Along the way" from the hounds on (including the hand-ins at the camp and Yashiro) until it's done, and the step after the hounds finishes the Spikes right there, instead of after Yashiro's escort.
- **Set Hearthstone steps say to set your hearthstone.** Many of them only said "Talk to <innkeeper>.", so after picking up a quest from the same person (Sebelia at the Summit of Eternity in Mount Hyjal, for example) the next step looked like it had nothing to do. They now end with "Set your Hearthstone to <town>." (184 steps across all guides.)
- **Fixed: the guide list now shows the 2.12.0 leveling order.** Leveling Codex lists a pack's guides by their internal names, so Mount Hyjal still showed last and Blackrock Depths before the Plaguelands, even though the route already went Plaguelands > Mount Hyjal > Blackrock Depths > Winterspring/Silithus. Mount Hyjal (all four leveling lists) and Blackrock Depths (both Dungeon Leveling lists) were renamed inside so the list follows the route. Your place in those guides and the steps you'd passed are carried over the first time you log in with this version.
- **Travel steps into another zone pass once you're there.** A step like "Cross the Darkwhisper Gorge into Hyjal." used to wait until you stood on its exact waypoint, even after you'd reached the zone another way. 132 travel steps ("Cross...", "Take the boat to...", "Enter...", "Travel to...") now pass as soon as you're in the zone their next step is in, however you got there. Steps that also ask you to do something on the way (talk to someone, buy or train something) still wait for you. Part of "Pass steps the game shows are done" in /tgc > General.
- **New: quest tooltips say where your route turns a quest in.** Hover a quest (in the EllesmereUI quest tracker, beside the map's quest log, or a quest link) and a TrepGuides section names the guide of the route you picked in /tgc that hands it in, in your class colour, with the step number under it, counted the way Leveling Codex's step bar counts (it says "done" once you're past it). Under that, "You're on step X of" your current guide: the step number is green while the hand-in is still ahead of you and red once you've passed it (later in the same guide, or a later guide). If the route only picks the quest up, it says so and where; if the quest isn't on your route at all, it says that, and names a Dungeon Quests or Riverglades guide that hands it in, if there is one. It can be turned off in /tgc > Bags.
- **New: the Leveling Codex step window says which step you're on** ("Step 38 of 115", above the step's instructions, for TrepGuides guides), counted the way its step bar counts. It can be turned off in /tgc > Step text.
- **Fixed: "Fly to Everlook from Nighthaven" for druids.** The druid flight master in Nighthaven, Moonglade only flies to Thunder Bluff (Rut'theran Village for Alliance), but Leveling Codex treated it like any other flight master and could send you there to fly to Everlook or anywhere else in Kalimdor. TrepGuides now tells Leveling Codex that this flight master only has that one flight, so the arrow picks a flight master that can really take you there. It also no longer counts Nighthaven as a place other flight masters fly to.

## 2.12.0
- **Experimental: new order for the last levels (55-60).** This is a trial of a different guide flow and may be reverted in a later version, depending on how it plays. Mount Hyjal now comes right after the Plaguelands instead of after reaching 60, so its quest XP counts toward leveling. Blackrock Depths now comes after Mount Hyjal, to cap off the last levels while you farm it for gear anyway. Winterspring/Silithus stays at the end as a top-up if you're still short of 60.
  - Dungeon Leveling (Horde): Felwood/Winterspring > Western/Eastern Plaguelands > Mount Hyjal > Blackrock Depths > Winterspring/Silithus I > II
  - Dungeon Leveling (Alliance): Winterspring > Western/Eastern Plaguelands > Mount Hyjal > Burning Steppes/Blackrock Depths > Winterspring/Silithus part 1 > part 2
  - SpeedRun (Horde): Felwood/Winterspring > Western/Eastern Plaguelands > Mount Hyjal > Winterspring/Silithus I > II
  - SpeedRun (Alliance): Winterspring > Burning Steppes > Western/Eastern Plaguelands > Mount Hyjal > Winterspring/Silithus part 1 > part 2
  - After the last guide the route still goes on into the Level 60 Prep guides. The Mage AoE route is unchanged.
- **Fixed: the route skipping its travel and notes after an old hand-in.** When a guide hands in a quest you already handed in during an earlier guide, Leveling Codex treated every travel and note step before that hand-in as done. For example, Bone-Bladed Weapons is handed in in Azshara and again at the end of Felwood/Winterspring, so after Cleansed Water Returns to Felwood the route jumped straight to "Accept A Strange Red Key", skipping the trip to Jaedenar and how to get the Blood Red Key. Hand-ins and objectives for quests picked up in an earlier guide now only show while that quest is in your quest log, and no longer make the route skip ahead.
- **Fixed: the route skipping ahead because you already had a quest.** The same skip also happened when a guide asked you to accept a quest you'd already picked up (earlier in the guide, or in an earlier guide): having it in your quest log made Leveling Codex pass every travel and note step before that pickup. Those repeat pickups (about 15-20% of a character's pickups) are now a note, "Accept X if you don't have it yet.", that passes by itself as soon as the quest is in your quest log or done. If you don't have the quest, the note still shows where to get it, and says that auto-accept won't pick it up there, so accept it yourself.
- **Mount Hyjal is now a 57-60 guide** (it was 60-60) and can be started from level 55. None of its quests needs more than level 57.
- Your progress in these guides is kept. The guide list may still show Mount Hyjal at the bottom; the next-guide order is the one above.

## 2.11.0
- **Fly steps know which continent you're on.** When a Fly step's flight is on the other continent, the step says so and gives the way across: your Hearthstone when it's set to a town on that continent (or how long until it's ready), otherwise the boat or zeppelin that gets you closest (for example "Go to the Booty Bay docks and take the boat to Ratchet"), then which flight master to fly from when you land. This works inside dungeons too, and on Leveling Codex's own guides as well as TrepGuides'.
- **Fly steps say it once.** "Fly to Marshal's Refuge. Talk to the flight master and choose Marshal's Refuge, Un'Goro Crater." now reads "Talk to the flight master and fly to Marshal's Refuge." (the step's header already names the flight point). A flight path you don't have yet still gets Leveling Codex's explanation of how to reach and learn it.
- **Flights the route skipped are back.** About 330 "fly there on the way" steps from the guides had been dropped, so the route could jump from a Hearthstone straight to a hand-in somewhere else. For example, after Sunken Temple: hearth, then "Turn in Zapper Fuel" in Un'Goro Crater with no flight in between. Now it says "Fly to Marshal's Refuge" first (and "Fly to Gadgetzan" before The God Hakkar).
- **"Hearth to Camp Taurajo" steps that are only for players bound there pass by themselves** when your Hearthstone is set somewhere else (57 steps). The next step then tells you how to get there from where your Hearthstone takes you.
- **Fly steps only name the flight master when you're at that flight point.** "Talk to Omusa" (Camp Taurajo) no longer shows while you're in Orgrimmar; elsewhere the step says "Talk to the flight master".

## 2.10.3
- **Every quest step inside a dungeon now has a waypoint.** In 2.10.2 this only worked where the guide marked the step as part of a dungeon. Now it also covers the guides that are a whole dungeon run (Dungeon Quests, 60Prep, Ragefire Chasm, Wailing Caverns, Maraudon, Zul'Farrak, Razorfen Kraul/Downs, Dire Maul, Uldaman, Sunken Temple, the WoW: Forever dungeons and more): about 380 steps that showed no arrow now point to the dungeon's entrance.
- **Bank and "buy these items" lists read cleanly.** Lines such as "Withdraw the following items from your bank:. [Draught of Water Breathing]" lost the stray period (about 110 lines).
- **Draught of Water Breathing** at the bank in Stormwind is no longer shown to Shamans, who have their own water breathing (a typo in the source guide had kept it for them). The step no longer shows "[!Warlock !Shmaan]" in its text.
- **Optional quest shares** from the same place are listed on one line instead of repeating the same "how to" once per quest.
- **No line said twice:** a few class-only lines (wand, class training) appeared twice in a row in the step's lines.
- **Bag advice:** the Empty Vials (Seeping Corruption) and the Crystal Infused Scale (starts Microcrystal Contamination) are now counted as quest items, so the bag advice won't suggest selling or banking them away.

## 2.10.2
- **A "Dungeon next" step before every dungeon run.** Right where the route sets off for a dungeon, a step says which dungeon is next and to get a group together, for example "Dungeon next: Sunken Temple. Get a group together for Sunken Temple now". This covers every dungeon in the Dungeon Leveling route (including the ones you switch on in `/tgc` > Dungeons, which only show when picked), the Dungeon Quests guides and the 60Prep key runs. Where the guide already says to find a group at that point, that step gets the same "Dungeon:" title instead of a second step.
- **Dungeons tell you to find a group again.** Before each dungeon the route now shows the guides' own prompt, for example "Now you should be looking for a group to Sunken Temple", along with the travel there ("Take the boat to Stranglethorn Vale", "Travel to Sunken Temple", "Zone into Sunken Temple"). These lines had been dropped, so the route jumped straight to the quests inside.
- **Quest steps inside a dungeon have a waypoint.** Hand-ins and objectives inside the instance (such as Secret of the Circle at the Idol of Hakkar) point you to the dungeon's entrance, instead of showing no arrow at all.
- **Steps say where to go.** About 120 "Travel here." steps now give the place or instruction from the guide ("Enter Razorfen Kraul.", "Travel to the Crossroads.", "Travel through the South Gate Pass into Loch Modan.").
- **Optional quest shares say what to do**, for example "Optional: Have somebody in your group share the following quest if possible: Jammal'an the Prophet."
- **Morrowgrain Research:** when you hand in the Seed Voucher, Bashana (Mathrengyl for Alliance) offers a second quest with the same name that needs an Evergreen Pouch and only grows Morrowgrain by chance. The step now says the guide skips it and to decline it.

## 2.10.1
- **Mage and Druid teleports no longer show for other classes.** Steps such as "Talk to Pala" in Thunder Bluff (Assisting Arch Druid Runetotem) said "Cast [Teleport: Thunder Bluff]" to every class. Lines that the guides meant for one class only, but that had been joined onto the next step for everyone, now show only for that class: the Mage teleports (Orgrimmar, Undercity, Thunder Bluff, Ironforge, Darnassus), the Druid's Teleport: Moonglade, and a few others such as the Rogue's [Anti-Venom] and thrown-weapon reminders.
- **Steps with lines for different classes keep their "Along the way" quests and "(Only if ...)" notes.** On about 360 steps, such as The Green Drake in Sunken Temple, these were dropped in game; they now show for every class.
- **A step whose lines are all for other classes now says what the step is** (for example "Use your Hearthstone.") instead of another class's line.

## 2.10.0
- **Quest names show in their difficulty colour in the step window.** "Accept The Bait for Lar'korwi" shows the quest name grey, green, yellow, orange or red against your level at that moment, like the quest log. The level comes from your quest log, then the QuestieDB addon if you have it, then Leveling Codex's own quest data; a quest none of them knows keeps the normal text colour.
- **Quest items and creatures stand out.** Quest items in the instructions, such as [Torwa's Pouch] and [Preserved Pheromone Mixture], are light blue, also when the guide shortens or pluralises the name ("[Scraping Vial]" for Unused Scraping Vial, "[Gorilla Fangs]"). Creatures the step's quests need, and those of the quests in your log, take the colour of Leveling Codex's Next step button in the theme you use. People to talk to ("Talk to Torwa Pathfinder", "Speak with ...") are light purple. Spells, food and other bracketed names keep the normal colour. The Along the way objectives use the same colours: items to collect in the item colour, creatures to kill in the creature colour, finished ones green.
- **"Along the way" has its own section.** The quests a step lists to do along the way are no longer tacked onto the end of the instructions. They show under the step, each with its objectives, counts and progress bars; finished objectives are ticked green. The ones you don't have are named on one line ("Not in your quest log: ..."), and ones you've turned in are left out.
- **The "Chain: part 3 of 3." line no longer touches the title bar.** In TrepGuides steps it now sits just above the instructions.
- **New Step text tab in `/tgc`** (or `/tgc text`): switch all of this off, or pick your own colours for quest items, creatures and NPCs from ten quick colours, the game's colour wheel (with its darkness slider) or any six-digit hex colour, with an example line. The Default and Theme buttons put the defaults back.
- **Expedition Salvation (Un'Goro Crater): the Crate of Foodstuffs has its own step again.** The crate step at the camp east of Marshal's Refuge stays until you've looted the crate, instead of passing by itself, and the Research Equipment step in the south-west now shows only the Research Equipment. Each step passes as soon as its own objective is done.
- **Fixed: quests that could never complete because the guide used the other faction's version.** Alliance: All Along the Watchtowers (Scholomance key) and Barov Family Fortune (Scholomance). Horde: Fire Plume Forged (Scholomance key) and Elven Legends (Dire Maul North). The Alliance Scholomance key guide now also has you hand in Clear the Way before taking All Along the Watchtowers, and the Alliance Barov Family Fortune hand-in at Weldon Barov is a turn-in step instead of a second "accept".
- **Fixed: three quests showed as "Quest 4673", "Quest 3343" and "Quest 13062".** They are The Blackwood Corrupted (ADV Darkshore Mage AoE), Forging the Shaft (ADV Searing Gorge Mage AoE) and Dark Heart (Feralas), and now complete like any other quest.
- **Fixed: hand-ins at the wrong person.** Lower Blackrock Spire's Message to Maxwell now completes at Marshal Maxwell (it used Stormwind Rendezvous' quest). The Azure Key is handed in to Lord Jorach Ravenholdt in Ravenholdt Manor, not Archmage Xylem.
- **Fixed: waypoints in the wrong place in Stormwind, Eastern Plaguelands and Redridge.** The ADV Mage AoE routes, the Onyxia and other attunement guides and the dungeon-key guides used the old Classic map positions there, up to 40 map units off (Bolvar, for example). They now match WoW: Forever's maps.
- **Waypoints filed under the wrong zone now show on the right map.** For example, Asterion and Gwennyth Bly'Leggonde in the Darkshore Mage AoE guide and Gubber Blump were on the Felwood map; Greywhisker was on Teldrassil instead of Darnassus. The spot itself is unchanged.
- **Each guide's levels now match its title.** In 40 guides the title and the levels Leveling Codex used disagreed ("SpeedRun - 46-47 - Feralas/Azshara" went by 44-48, Horde Swamp of Sorrows 37-38 by 380). Now the recommended levels in the title decide when a guide shows as Outleveled and how early it can be started.
- **Clearer step text.** Class tips are no longer cut off mid-sentence ("...reset once you've..."), and Tier 0.5 and flight steps no longer show other classes' tips with their [Class] labels. Quest names in "(Only if ...)" keep their capitals, and when the condition is about an earlier quest of the same name it says "the other part of ...". A step no longer lists its own quest under Along the way. Item lists read "[Darkshore Grouper], [Strider Meat]" instead of ":. [Darkshore Grouper]. [Strider Meat]", and grind steps say how far to grind once. Doubled punctuation ("Kobold!.", "Until...."), repeated words and sentences, leftover "\n", ".goto" and "/." text, and typos (Archamge, perimiter, plataeu) are gone.

## 2.9.2
- **Quests that start from an item now say so.** A step like "Accept Winterfall Firewater" used to look like there was someone to talk to at the waypoint. It now says to right-click the item that starts it, for example "Accept Winterfall Firewater: right-click the [Empty Firewater Flask] in your bags to start it." This covers 45 item-started quests across the routes (Westfall Deed, Chen's Empty Keg, Owatanka's Tailspike, Crudely-written Log and others).

## 2.9.1
- **Bag advice: items for repeatable hand-ins now say KEEP instead of DESTROY or VENDOR.** The tooltip says who takes them, where, how many each hand-in needs and how many hand-ins you have. Patch of Tainted Skin goes to Salve via Skinning in Felwood (Arathandris Silversky for the Alliance, Maybess Riverbreeze for the Horde) for Cenarion Plant Salve, if you have Skinning. Severed Legashi Horn goes to Ekkal at the Ruins of Eldarath in Azshara for Timbermaw Hold reputation, until you're Exalted.

## 2.9.0
- **Auction prices are now kept for each auction house, and no auction addon is needed.** TrepGuides saves the lowest price it sees at your faction's house and at Blackwater, with when it saw it, from every scan or search made at the auction house, whichever addon makes it. Auctionator's scan, a full scan by Goldwright or TradeSkillMaster, and searches in the default auction window all count. Each price row now says how old it is ("seen 2h ago").
- **New: the TrepGuides auction scan panel.** It opens beside the auction window, with a button that does a full scan of the house you're at, and shows how many prices are saved for each house and when each was last scanned. If you close it, it stays closed until you click the TrepGuides Scan tab under the auction window. Without an auction addon, TrepGuides also scans by itself when you open the auction house. The game allows one full scan per 15 minutes per account, whichever addon asks, so a second house has to wait. The tab and the automatic scan can both be turned off in `/tgc` > Bags. `/tgc scan` does a full scan from chat.
- **Fixed: a price could be shown for the wrong house.** Before, TrepGuides guessed which house an Auctionator price came from by the day you visited each house, so a scan at one house could show up under the other, or as "not scanned yet". Now each price is saved where it was seen. With Goldwright, each house uses the newer of its price and yours. A price from Auctionator or TradeSkillMaster alone is shown as one "house unknown" row instead of a guess.
- **A Fly step to a flight path you don't have now says so straight away.** Leveling Codex already shows the way (fly to the closest flight path you have, then ride on and learn it), but only after it has seen your flight map in that session. After every login or /reload, a step like "Fly to Flame Crest" looked normal until you opened a flight map. TrepGuides now remembers your flight map on each continent for each character, with the flight paths you learn later, and hands it to Leveling Codex when you log in. Open a flight map once on each continent to start it off.
- **The Key to Freedom (Searing Gorge) no longer assumes you have the key.** The [Grimesilt Outhouse Key] that starts it is a random drop, so the quest is now marked optional on every route that has it. The step says which Dark Iron dwarves drop the key and that no later step needs the quest, so you can farm it or click Next to skip it. With the key, right-click it to accept the quest and the step passes by itself; the outhouse turn-in only shows while you have the quest. Before, a plain "Accept The Key to Freedom" step and the turn-in both waited for Next if you had no key.
- **Bag advice: the Goblin Transponder says KEEP instead of DESTROY.** It's how the Horde reach Gnomeregan: with it in your bags, Scooty's pad in Booty Bay takes you to Gnomeregan and back, so you still need it after Gnomer-gooooone! is turned in. Scooty may not give you another one if you throw it away.

## 2.8.0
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

- **Bag advice: quest items a quest giver hands you no longer say DESTROY before or after that quest is in your log.** With QuestieDB installed, TrepGuides now also checks the quests on your route, not just the ones in your quest log: an item a route quest hands you, needs or asks for says KEEP (or BANK when that quest is more than 3 levels ahead), and once you've turned the quest in it says "Its quest is done". For example, Linken's Training Sword on the Horde routes said DESTROY whenever It's a Secret to Everybody wasn't in your quest log. On the Alliance routes, where the guides bank the sword in Gadgetzan and take it out in Felwood, it now says "Its quest is done" after the turn-in instead of KEEP.
- **Bag advice: DISENCHANT on soulbound items only for an enchanter.** "Suggest disenchanting even without Enchanting" (for an alt or a friend who disenchants for you) now only covers items you can hand over: Bind on Equip items, and items bound to your account. A soulbound item only says DISENCHANT on a character that has Enchanting; otherwise it shows its next-best option, and its Disenchant row says why.
- **Bag advice says when QuestieDB isn't loaded.** A quest item with no known use adds the line "QuestieDB isn't loaded, so items a quest giver hands you can't be checked", so you know not to trust DESTROY on it. New command `/tgc item` shows what the bag advice knows about the last item you hovered: your level and route, whether QuestieDB is loaded (and the game's reason if not), the quests it links the item to, and your quest log.

**Unchanged**
- Bag advice otherwise works as before: the KEEP / BANK / AUCTION / VENDOR / DISENCHANT / DESTROY tooltips, your route's quests and bank stops, dungeon keys, prices, and QuestieDB for the quest items the guides don't name.
- "Pass steps the game shows are done" works as before for destroying, banking or taking out items, collecting or buying items, training spells, equipping an item, a death skip and reaching a zone.
- Your route, dungeon picks and other `/tgc` settings are kept.

## 2.7.3
- Auto-accept and auto turn-in now carry on through every quest the guide wants at one NPC or wanted board. Before, it turned in or accepted the first and stopped, because the NPC's list came back before the guide had moved to the next step.

## 2.7.2
- Bag advice: a quest item no longer says DESTROY when a quest in your log hands it to you or uses it without listing it as an objective (Linken's Training Sword with It's a Secret to Everybody). This reads QuestieDB.
- Bag advice: an item your route banks later now says KEEP until that bank stop, instead of DESTROY (Linken's Training Sword below level 49).
- The Monogrammed Sash: the accept step now says to kill the elite Mok'rash and loot the sash from him first.
- Facing Negolash: the steps now say you need 5 Junglevine Wine as well as the 10 wings.

## 2.7.1
- Bag advice reads QuestieDB (installed alongside from CurseForge) to recognise quest items the guides don't name, such as items a quest giver hands you and items that start a quest, so they show KEEP or BANK instead of DESTROY. Without QuestieDB everything else works as before.
- The Crystals of Power step in Un'Goro now lists the four crystal colours and says you pick up the quest from J.D. Collie at Marshal's Refuge.

## 2.7.0
- Steps move on by themselves once the game shows they're done, instead of waiting for you to click Next: destroying, banking or taking out items, collecting or buying items, training spells, reaching a level, abandoning quests, equipping an item, landing from a flight, using or setting your hearthstone, a death skip and reaching a zone. Turn it off in `/tgc` > General or with `/tgc steps`; Next still works as before.
- "Destroy items" steps that listed several items are one step now. Before, the extra items made a second, vaguer "Destroy the listed items" step (for example in Un'Goro Crater after It's a Secret to Everybody).
- About 200 empty "Use the item" steps are gone; the quest step they sat next to already says which item to use. Quests you start from an item no longer show "Complete the objectives" before "Accept" (for example Williden's Journal).
- Bag advice follows your route's own bank steps: an item the route puts in the bank (for example Linken's Training Sword) shows BANK with the level and guide where the route takes it back out, instead of DESTROY, and KEEP once it's been taken out. Items your route tells you to get rid of say so.

## 2.6.0
- New Bags tab and item tooltip advice. Hover an item in your bags to see what to do with it in one colour-coded word: KEEP (green) for a quest in your log or later on your route, BANK (orange) for a quest further ahead or a dungeon key or boss summon such as the Mallet of Zul'Farrak (KEEP while you're in that dungeon), or the best payout: AUCTION (gold), VENDOR (blue), DISENCHANT (purple) or DESTROY (grey). Quest items whose quest is done, or that nothing on your route uses, say so, and it tells you how many you have beyond what the quests need.
- Underneath, the vendor price, your faction's auction house and Blackwater (each after its cut, 5% and 15%) and the disenchant value each get a row, with the one to use highlighted. Prices come from Goldwright, Auctionator or TradeSkillMaster; without any, vendor prices only. `/tgc bags` opens the settings.

## 2.5.7
- Quest pickups that follow a turn-in at the same quest giver now only show if you finished the earlier quest. Before, a step like "Accept Return to Fel'Zerul" in The Hinterlands showed even if you never did The Atal'ai Exile, so the quest wasn't there to accept.
- Some quest objectives that have a separate Hardcore version (for example placing The Final Message to the Wildhammer in The Hinterlands, Silver Heart, Aquementas) were shown as a plain waypoint for non-Hardcore players, so the guide could move past them. They are now proper objective steps for that quest.

## 2.5.6
- Each version's notes now list only what changed in the addon.

## 2.5.5
- CurseForge file notes now come from this changelog instead of the git commit log.

## 2.5.4
- Hold **Shift** (not Alt) to stop auto-accept, auto turn-in and auto-fly for a moment in TrepGuides guides. You can pick Shift, Ctrl or Alt in `/tgc` > General.

## 2.5.3
- Auto-fly now works in TrepGuides guides too, following your Codex "Auto-fly" setting like Codex does: on a flight step it opens the flight map at the flight master and takes the guide's flight, on a flight path step it opens the map so you learn it, and on a bind step it picks "Make this inn your home" at that step's inn. The bind's confirmation stays yours. Hold Alt to pick your own flight.
- `/tgc status` shows whether auto-fly is on.

## 2.5.2
- Auto-accept and auto turn-in work again in TrepGuides guides. Leveling Codex switches its own quest automation off while a guide pack's guide is open, so TrepGuides now does it for its guides, following your Codex settings (Auto-accept, Auto turn-in), the same way Codex does: only the step's quest, never in combat, hold Shift to stop it, and a reward choice or a cost is left to you.

## 2.5.1
- `/tgc status` shows the version in chat and opens the new About tab (version, Leveling Codex version, guides registered, route, link for updates).
- The settings window's title shows the version.

## 2.5.0
- At the end of your route, auto-next continues into the level 60 prep guides: the dungeon keys, the Onyxia attunement, then the Tier 0.5 set.

## 2.4.1
- Left out the Molten Core, Blackwing Lair and Naxxramas attunements, and the steps that only lead into those raids: they aren't in WoW Forever yet.

## 2.4.0
- New `60Prep` list: attunements, dungeon keys and the Tier 0.5 set quests.
- Class-only quests and instruction lines now show only for that class.

## 2.3.0
- Steps that only apply in some cases are shown only when they apply; guides show Complete and Outleveled in Codex's list.

## 2.2.x
- Auto-next keeps going when you click Next through a guide's last steps, skips guides you've already done, and redraws Codex's step window. `/tgc debug` added.
- First public release.
