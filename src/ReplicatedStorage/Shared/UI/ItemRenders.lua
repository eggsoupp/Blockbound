--[[
	ItemRenders

	Flat pictures of the items that have a 3D model but no pixel sprite (the
	weapons, tools and pickaxes), so a slot shows an image instead of a live
	ViewportFrame. Each one is the item's own slot view - same pose, framing
	and light as Shared.UI.ItemPreview - rendered once in Studio and packed on
	one atlas. Shared.UI.ItemThumbnails draws them; ItemPreview.fillSlot
	leaves these items alone.

	Why: a ViewportFrame renders again every time it is shown. A bag of ~30
	weapons cost 120-300 ms of hitch each time the inventory opened (render
	CPU up to 119 ms a frame, measured 2026-11-26); images cost nothing.

	  Atlas     the uploaded image (Decal 106371260578922, group 275555347)
	  CellSize  texels per item on the atlas
	  Items     item name -> top-left of its cell, in texels

	REGENERATING (a new weapon without a sprite falls back to a live view
	until it is added here): assets/item-icons/renders/README.md.
]]

return {
	Atlas = "rbxassetid://112685747091607",
	CellSize = Vector2.new(120, 120),
	Items = {
		ArcaneIncaAxe = Vector2.new(2, 2),
		BlackHalberd = Vector2.new(126, 2),
		BloodKatana = Vector2.new(250, 2),
		Bloodfang = Vector2.new(374, 2),
		BloodmoonGiantSword = Vector2.new(498, 2),
		CopperPickaxe = Vector2.new(622, 2),
		CopperSword = Vector2.new(746, 2),
		DarkSword = Vector2.new(870, 2),
		DevFlight = Vector2.new(2, 126),
		DragonSword = Vector2.new(126, 126),
		EarthSword = Vector2.new(250, 126),
		FlameCurvedSword = Vector2.new(374, 126),
		FlameHammer = Vector2.new(498, 126),
		GoldPickaxe = Vector2.new(622, 126),
		GoldSword = Vector2.new(746, 126),
		GoldenHammer = Vector2.new(870, 126),
		GoldenHandAxe = Vector2.new(2, 250),
		GoldenSpear = Vector2.new(126, 250),
		HeroSword = Vector2.new(250, 250),
		IronPickaxe = Vector2.new(374, 250),
		IronSword = Vector2.new(498, 250),
		Katana = Vector2.new(622, 250),
		LightLance = Vector2.new(746, 250),
		LightningSword = Vector2.new(870, 250),
		MagicSword = Vector2.new(2, 374),
		MythrilPickaxe = Vector2.new(126, 374),
		MythrilSword = Vector2.new(250, 374),
		PaladinHammer = Vector2.new(374, 374),
		RustedAxe = Vector2.new(498, 374),
		RustedHammer = Vector2.new(622, 374),
		RustedKatana = Vector2.new(746, 374),
		RustedSpear = Vector2.new(870, 374),
		Scythe = Vector2.new(2, 498),
		SkullScythe = Vector2.new(126, 498),
		SkullSword = Vector2.new(250, 498),
		SkybreakerPick = Vector2.new(374, 498),
		SpikedClub = Vector2.new(498, 498),
		SteelAxe = Vector2.new(622, 498),
		SteelGreatsword = Vector2.new(746, 498),
		SteelHammer = Vector2.new(870, 498),
		SteelHandAxe = Vector2.new(2, 622),
		SteelSpear = Vector2.new(126, 622),
		SteelTomahawk = Vector2.new(250, 622),
		-- StoneAxe and WoodAxe: drawn from their old models (the voxel stone axe and
		-- a non-pack wood axe). Both are the cozy-pack axe now (2026-11-30), so they
		-- use a live view until the next re-render puts them back.
		-- StoneAxe = Vector2.new(374, 622),
		StonePickaxe = Vector2.new(498, 622),
		StoneSword = Vector2.new(622, 622),
		TestAxe = Vector2.new(746, 622),
		TestPickaxe = Vector2.new(870, 622),
		TestSword = Vector2.new(2, 746),
		Thunderveil = Vector2.new(126, 746),
		ValhallaAxe = Vector2.new(250, 746),
		VoidPickaxe = Vector2.new(374, 746),
		VoidReaver = Vector2.new(498, 746),
		WaterSword = Vector2.new(622, 746),
		-- WoodAxe = Vector2.new(746, 746),
		WoodPickaxe = Vector2.new(870, 746),
		WoodSword = Vector2.new(2, 870),
		WoodenClub = Vector2.new(126, 870),
		WoodenHammer = Vector2.new(250, 870),
		WoodenKatana = Vector2.new(374, 870),
		WoodenSpear = Vector2.new(498, 870),
	},
}
