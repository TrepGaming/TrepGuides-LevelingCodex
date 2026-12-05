# Version history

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
