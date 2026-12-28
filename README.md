# See You Soon

Tucks every add-on's minimap button into one button on the minimap's edge.

## Install

1. Close WoW.
2. Unzip into `World of Warcraft\_forever_\Interface\AddOns` so you have `AddOns\SeeYouSoon\SeeYouSoon.toc`.
3. Start WoW and make sure **See You Soon** is ticked on the AddOns screen.

## Using it

- **Hover** over the bag button on the minimap's edge: a drawer opens with all your add-on buttons. Click the one you want. Move the mouse away and the drawer closes.
- **Click** the bag button to keep the drawer open. Click it again, or click anywhere else, to close it.
- **Right-click** the bag button for settings. The add-on button by the minimap opens them too.
- **Drag** the bag button to slide it around the minimap's edge.
- The small number on the bag is how many buttons are inside.

## Settings

- **Buttons in the drawer:** every add-on button it found, with a tick box. Untick one to put it back on the minimap's edge (handy for the ones you click all the time). Tick it to tuck it away again.
- **Open the drawer when I hover:** untick it if you'd rather click to open.
- **Hide the clock on the minimap:** handy if something else already shows you the time.
- **Hide the game's add-on list by the minimap:** the small numbered button under the calendar. Add-ons that were only on that list get a button in the drawer, so you can still open them.
- **Buttons per row:** how wide the drawer is.
- **Look again:** searches the minimap again, if an add-on made its button late.
- **Debug log:** everything See You Soon found, skipped (and why) and did, ready to copy and send.

Blizzard's own minimap buttons (tracking, calendar, mail, the add-on button) and map pins are left alone.

The debug log is also saved in `WTF\Account\<account>\SavedVariables\SeeYouSoon.lua`.

## Errors get saved

An error recorder ships in all of Dave's add-ons (Last Watch, Tendwell, Stashwise, Handiwork, See You Soon, Chat Scribe). Any error one of them hits is saved with the add-on, version, message, where it happened and how often, in that add-on's own file in `WTF\Account\<account>\SavedVariables`. The first time a new error happens, a small notice pops up with a **Show errors** button; to copy the list, click in the window and press Ctrl+A, then Ctrl+C.

**Sending them in:** off unless you switch it on, in this add-on's settings or under Options > AddOns > Add-on errors. Errors then go to the person who makes the add-on: one at a time, slowly, each different one once, with a count and your character's name. Nothing else is sent.
