# Changelog

## 0.17.0

- New Dungeons tab: 35 dungeons and wings as picture cards, in level order, with the loot of each boss and rare.
- The Raid tab follows the same layout: raid cards first, then the bosses with Fight Summary and Loot.
- Opening a boss shows a small portrait of it over the picture of the raid or dungeon.
- Search either tab by raid or dungeon, boss or item name. Clicking an item opens the boss that drops it, with the item marked.
- Loot now shows the game tooltip of each item next to its icon, in raids and dungeons, without having to hover it.
- The armor and weapon filters are the same in both tabs, with more room for their text.
- New minimap button with the GuildFolk logo: click to open the window, drag to move it around the map, right-click for options, including hiding it. /gfolk minimap hides it or brings it back.
- Loot data from AllTheThings (MIT).

## 0.16.0

- The addon is now called GuildFolk (it was Guild_DDD), a name that fits any guild.
- New logo, also shown in the game addon list.
- Your saved data, options and shopping list come along on their own. The small Guild_DDD folder in the download is only there to carry them over: keep it enabled.
- Guildmates who still have Guild_DDD keep sharing recipes with you, and are told about this version.
- /gfolk and /guildfolk open the window. /ddd still works.
- WowUp now shows only the version number.
- The Bosses tab is now called Raid, and each boss has two parts: Fight Summary and Loot.
- Loot lists what each of the 23 raid bosses drops, with filters for cloth, leather, mail, plate, accessories and relics, and for one-hand, two-hand, staff, off-hand, bow, gun, crossbow, wand and thrown weapons. Filters add up, stay on from boss to boss, and the boss list shows how many matching items each one has.
- Hover an item to see it, Shift+click to link it in chat, Ctrl+click to try it on.
- Fight notes checked against Blizzard's hotfixes: Nythus' brambles can no longer be stunned, healing Ala'ro starts the Elder Minderel fight, Lady Starsong's spells ignore line of sight, and Anara resets if she leaves her area.
- The notes now follow the game language, Portuguese or English. The language button and the review date are gone.

## 0.15.0

- Recipes a member does not know now show where they come from: vendor, trainer, quest or drop, with a coloured tag in the list and filters for each one.
- Clicking one of them shows who sells or teaches it, the zone and the coordinates, closest first and only for your faction. A button marks the place on the map (TomTom is used if you have it).
- If the recipe is an item, a button adds it to the shopping list to look for it at the auction house.
- Prices show up once someone in the guild with Guild_DDD opens that vendor or trainer, and are shared with everyone else.
- Source data from AllTheThings (MIT). It covers about 90% of the recipes; the rest say the source is still unknown.

## 0.14.0

- New Bosses tab with short notes for the 23 raid bosses of Hyjal Summit, Barrow Deeps and Onyxia's Lair, split into tank, healing and damage.
- Raids, bosses and each part of the notes collapse with a click, and stay that way the next time you open the game.
- Where public guides disagree, the notes show both options and who recommends each one.
- The notes can be read in English or Portuguese, whatever the game language is. A button copies the link to the video of the fight on WoWF Guides.

## 0.13.2

- Fixed the guild invite button, which the game was refusing. It now sends /ginvite with the name you typed.

## 0.13.1

- Fixed box and button borders that lost a side at some UI scales.

## 0.13.0

- The chat tab has a player search above the member list. It finds offline members too, ignores accents, and accepts names with two words.

## 0.12.0

- Clicking the rank box now brings up the game's own rank box in the same place, so any rank is one direct change with a single message. The guild window stays open.
- If the game does not allow it, the addon list opens instead, one rank at a time.

## 0.11.7

- Removed the click counts and the extra box from the rank list. For a distant rank the list stays open and the same line takes the next step.

## 0.11.6

- Picking a rank several steps away no longer opens the original guild window. A small box shows the next rank and how many clicks are left.
- The next click waits until the guild list shows the new rank, so a promotion is never sent twice.

## 0.11.5

- Changing a rank no longer repeats the promotion message in chat. Each click sends one change, to the next rank up or down.
- Ranks further away open the original guild window, with a note on what to pick. The game only lets its own window jump several ranks at once.

## 0.11.4

- Fixed rank changes, removing members and leaving the guild doing nothing. The game was ignoring the click with its default "cast on key down" setting.
- If you try a rank change several times, only the last try shows a warning.

## 0.11.3

- The "Change rank" button is gone. If your rank allows it, the member's rank is now a dropdown that shows the current rank and opens the list, as in the original window.
- The "Edit notes" button is gone too. Notes you can edit are text boxes on the member's card: click, type and press Enter.

## 0.11.2

- The buttons on a member's card and entry are aligned in a grid of equal buttons, whatever your rank allows.

## 0.11.1

- Clicking a name in the chat tab opens a card beside the window instead of jumping to the professions tab. The card has a "See professions" button.
- Fixed a Lua error when you stopped dragging the window.

## 0.11.0

- A member's entry can now change their rank, edit their public and officer notes, and remove them from the guild. Each button only shows if your rank allows it, and removing asks for confirmation.
- Right-clicking a name opens a menu with the original window's options: add friend, invite, whisper, ignore, report and copy name. Reports go through the original window, because the game refuses them from addons.
- Members are sorted by level, then rank, then name, with online members first.
- Officer notes are shown to those who can read them. They are never shared by the addon.

## 0.10.0

- New "Invite to guild" button for members whose rank can invite. It takes two-word names and shows the game's answer.

## 0.9.3

- Fixed Shift+click on a recipe putting an empty link in the chat. The link now has the recipe name.

## 0.9.2

- The recipe panel now opens to the right of the window, so the member list keeps its full size and columns.
- Recipes of every profession are grouped under the game's own headings, also for guildmates' professions you don't have.
- Fixed a recipe group that showed up without a name.
- Season of Discovery recipes, which can't be learned in WoW Forever, no longer show as unknown.

## 0.9.1

- Member lists are sorted by guild rank, then by name. Online members stay on top.

## 0.9.0

- A member's recipes now have their own full-height panel beside the member's professions, with larger rows. The list shrinks while it is open; the X brings the full list back.

## 0.8.0

- The guild message of the day stays at the bottom of the chat, like in the original window. Click it to copy its link.
- The chat member list shows the original leader and officer crowns. Hover a name to see rank, level, race, class and zone.
- Recipes are grouped under the game's own headings (for example Runed Enchanting Rods, Wizard Oils), which open and close with a click.
- The "All" recipe filter is gone: pick between known and unknown.

## 0.7.0

- Your recipes are read when you log in, without opening each profession window, and shared with guildmates who use the addon. Both of you need this version for that; opening a profession window still works as before.
- `/ddd status` shows how many of your recipes were found.

## 0.6.2

- Shopping list: items sold by NPC vendors are now searched at the auction house too, with a notice that an NPC sells them.

## 0.6.1

- Shows the addon version at the top of the window.

## 0.6.0

- The addon follows the game language: Portuguese on Portuguese clients, English on all others.
- Opens on guild chat, with recent history and the member list. Professions have their own tab.
- For members who use the addon, every recipe of the profession is listed as known or unknown, with search by name.
- Clicking a recipe opens a popup with its materials and who crafts it.
- Tells you in game when a guildmate is running a newer version of the addon.
- Shopping list: add a recipe's materials, then check prices and buy them in order at the auction house, one click per purchase. Buying is new and has only been tested in a simulator, so try one cheap item first.

## 0.1.3

- First public release.
