# ErenorCraftingCount

A small addon for the **WoW: Forever** client. In the profession window, in place
of the game's own count on each recipe, it shows `[A/B/C]`: how many you could make

- **A** (white): with your bags, as the game's own count
- **B** (light blue): with your bags **plus reagents sold by vendors** (bought as needed)
- **C** (light purple): with what **all your characters** own (bags, bank, mail, guild
  bank) plus vendor reagents. Needs the
  [Syndicator](https://www.curseforge.com/wow/addons/syndicator) addon.
  Without it you see only `[A/B]`.

Example: `Heavy Linen Bandage [2/5/12]`

- `∞` means every reagent is sold by a vendor: no limit.
- Nothing is shown when you cannot make the recipe in any way.
- Only your own professions: a linked or guild profession keeps the game's own count.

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
No settings, no slash commands.
