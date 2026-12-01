# Item renders

`item_renders.png` is one atlas of slot pictures for every item that has a
3D model but no pixel sprite: the weapons, tools and pickaxes (61 on
2026-11-26). Each one is the item's own slot view, with the same pose,
framing and light as `Shared.UI.ItemPreview`. It was rendered once in Studio.

`Shared.UI.ItemRenders` holds the atlas id and where each item sits.
`Shared.UI.ItemThumbnails` draws them, and `ItemPreview.fillSlot` skips
these items.

## Why

A slot used to hold a live `ViewportFrame`. Roblox renders a ViewportFrame
again every time it is shown. About 0.5 ms of render CPU each sounds cheap,
but a bag of ~30 weapons gave a 120-300 ms hitch on every inventory open
(render CPU up to 119 ms in one frame). The hotbar paid it on every respawn
too. An image costs nothing.

## Asset

| What | Id |
| --- | --- |
| Decal (group 275555347) | 106371260578922 |
| Image (`ItemRenders.Atlas`) | 112685747091607 |

The atlas is 992 x 992: 8 columns of 120 px cells with a 2 px gap round
each cell.

## Adding or redrawing items

A new weapon with no entry still works: it falls back to a live view.
To give it a picture:

1. In the Studio copy only, set `ItemRenders.Atlas = ""`. Press Play with
   any weapon or tool in the bag.
2. From a Client execute, run `IconSheet.lua` (page 1 on black).
3. Run `capture.ps1 -Out <dir>\p1_black.png`. It uses PrintWindow, so
   Studio must not be minimised.
4. Run `_G.iconBgColor(true)`, then capture `p1_white.png`.
5. Run `_G.iconBgColor(false); _G.iconPage(2)`, then capture
   `p2_black.png`, then the white one. Add more pages if needed.
6. Run `pack.ps1 -Dir <dir> -NamesCsv (_G.iconNames joined by ",")`.
   It cuts each cell, recovers exact alpha from the black and white pair,
   writes the atlas, and prints the `Items` lines.
7. Upload the PNG as a Decal to the group (Open Cloud, `assetType` Decal).
   Read its image id with `InsertService:LoadAsset(decalId)` (Decal.Texture).
   Then update `ItemRenders.Atlas` and `Items`.
