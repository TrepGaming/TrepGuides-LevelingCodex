# Version history

## 2.6.1
- Quest items the quest giver hands you (such as Linken's Training Sword) are now known, so they no longer show DESTROY while their quest is still going. Bag advice now knows about many more quest items: every quest item tied to a quest on your route.
- Items your route puts in the bank show BANK until the guide that takes them back out (with its level and name), even while their quest is in your log. Items your route tells you to get rid of say so.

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
