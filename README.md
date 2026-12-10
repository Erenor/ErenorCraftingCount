# ErenorCraftingCount

A small addon for the **WoW: Forever** client. In the profession window, in place
of the game's own count on each recipe, it shows `[A/B/C]`: how many you could make

- **A** (white): with your bags, as the game's own count
- **B** (light blue): with your bags **plus reagents sold by vendors** (bought as needed)
- **C** (light purple): with what **all your characters** own (bags, bank, mail, guild
  bank, if you turn it on in the settings) plus vendor reagents. Needs the
  [Syndicator](https://www.curseforge.com/wow/addons/syndicator) addon.
  Without it you see only `[A/B]`.

Example: `Heavy Linen Bandage [2/5/12]`

- `∞` means every reagent is sold by a vendor: no limit.
- Nothing is shown when you cannot make the recipe in any way.
- Only your own professions: a linked or guild profession keeps the game's own count.
- When a recipe's name is long, the numbers sit at the end of the row, over the
  end of the name.
- Forgot what the numbers mean? Hover the **?** left of the skill bar at the top of
  the profession window: it shows the legend, in your colours. Click it for the settings.

## In the recipe panel

Under each reagent of the selected recipe, a line of its own:

- `sold by vendors` (light blue): a vendor sells it
- `bank/mail: 78 · alts: 46 · guild: 12`: what this character has in its bank and
  mail (green), what your other characters have (light purple), and what your
  guild banks hold (gold, only if guild banks are turned on in the settings).
  A part that is 0 is left out. These numbers need Syndicator.

## Settings

Type `/ecc`, click the minimap button (the book), or open the game's
Options > AddOns > ErenorCraftingCount. There you can:

- see whether Syndicator is active
- turn column C on or off
- count guild banks, in column C and in the recipe panel (off at first)
- turn the counts in the recipe panel on or off
- change the colours of A, B and C
- see the vendor items learned so far, and forget one (the X) or all of them
- show or hide the minimap button (drag it to move it around the minimap)
- turn the "newer version available" notice on or off

## New versions

To tell you when there is an update, the addon sends its version number (for
example `V:0.3.0`) to your guild and your group, as a hidden addon message: it
never shows in anyone's chat. When someone there has a newer version, you get one
line in your own chat, at most once per session and never in combat. You can turn
the notice off in the settings.

`/ecc versionlog` turns on (or off) a line in your own chat for every version
message sent and received, to see what the addon does.

## Vendor reagents are learned, not built in

The addon remembers which items vendors sell (for gold, in unlimited supply) when
you **open a vendor's window**. This is shared by all your characters. Until you
have visited the vendor that sells, say, Coarse Thread, B and C count it like any
other reagent.

## Install

1. Go to [Releases](../../releases) and download `ErenorCraftingCount-x.y.z.zip`
   (not the green "Code > Download ZIP" button).
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`.
   You should end up with `...\AddOns\ErenorCraftingCount\ErenorCraftingCount.toc`.
3. Restart the game (or `/reload` if it was already installed).

To update, delete the old `ErenorCraftingCount` folder and repeat.

## Libraries

The minimap button uses LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and
LibDBIcon-1.0, included unchanged in `ErenorCraftingCount\Libs\`.
