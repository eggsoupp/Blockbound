# Structure blocks waiting for art

192 blocks, all working as placeholders. Nothing here blocks play.

**Swapping one in:** put a Part with exactly the id below in `ReplicatedStorage.TerrainAssets.Blocks`. Code does not change.

- **4-stud cube:** a 4x4x4 Part with a Texture on each face, like the other blocks.
- **Prop in one cell:** a 4x4x4 Part with the attribute `CellArt`, the art welded to it as children. Props that turn need only this one model; the `_R1`..`_R3` facings are built from it.
- **Chests:** Models in `ReplicatedStorage.TerrainAssets.WorldChests`, named `Cache`, `Stash`, `Hoard`, or per biome like `DesertHoard`. Pivot at the bottom middle, front +Z. Lid parts are named `Lid...`, with a part named `Hinge` whose X axis is the hinge line.
- **What is still missing:** `/bbstructures missing` prints it in game.

## Overgrown Farmhold (Plains, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `FarmholdFoundation` | 4-stud cube | Fieldstone footing, warm grey. | Cobblestone texture, tinted |
| `FarmholdMossStone` | 4-stud cube | The fieldstone overgrown with moss. | Cobblestone texture, tinted |
| `FarmholdTimber` | 4-stud cube | Dark weathered oak beam. | OakPlank texture, tinted |
| `FarmholdWall` | 4-stud cube | Pale clapboard wall. | BirchPlank texture, tinted |
| `FarmholdRot` | 4-stud cube | The clapboard gone grey and split. | BirchPlank texture, tinted |
| `FarmholdBarn` | 4-stud cube | Faded red barn board. | OakPlank texture, tinted |
| `FarmholdFloor` | 4-stud cube | Worn floor boards. | OakPlank texture, tinted |
| `FarmholdThatch` | 4-stud cube | Straw thatch with a ragged edge. | Sand texture, tinted |
| `FarmholdShingle` | 4-stud cube | Slate-blue wooden shingles. | OakPlank texture, tinted |
| `FarmholdPath` | 4-stud cube | Packed dirt path. | Dirt texture, tinted |
| `FarmholdSoil` | 4-stud cube | Tilled dark soil in furrows. | Dirt texture, tinted |
| `FarmholdLeaves` | 4-stud cube | Ivy and leaves, a full block. | plain colour and material |
| `FarmholdGlass` | 4-stud cube | Dusty window pane. | tinted see-through cube |
| `FarmholdWater` | prop in one cell | Still well water, low in its cell. | a few plain boxes |
| `FarmholdCrop` | prop in one cell | Wild wheat gone to seed. | a few plain boxes |
| `FarmholdWeed` | prop in one cell | Tall weeds. | a few plain boxes |
| `FarmholdFence` | prop in one cell | Broken farm fence. | your decor model "WoodFence" |
| `FarmholdBarrel` | prop in one cell | Old farm barrel. | your decor model "Barrel" |
| `FarmholdCrate` | prop in one cell | Produce crate. | your decor model "SupplyCrate" |
| `FarmholdHay` | prop in one cell | Mouldering hay bale. | your decor model "HayBale" |
| `FarmholdTrough` | prop in one cell | Dry trough. | your decor model "WaterTrough" |
| `FarmholdTable` | prop in one cell | Kitchen table. | your decor model "WoodenTable" |
| `FarmholdChair` | prop in one cell | Kitchen chair. | your decor model "WoodenChair" |
| `FarmholdShelf` | prop in one cell | Pantry shelf. | your decor model "Bookshelf" |
| `FarmholdHearth` | prop in one cell | Cold stone hearth. | your decor model "StoneFireplace" |
| `FarmholdLamp` | prop in one cell | Guttering lantern. | your decor model "Lantern" |
| `FarmholdScarecrow` | prop in one cell | Tattered scarecrow. | your decor model "Scarecrow" |

## Forager's Camp (Plains, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `CampLog` | 4-stud cube | Rough log. | OakPlank texture, tinted |
| `CampPlank` | 4-stud cube | Split-log board. | OakPlank texture, tinted |
| `CampCanvas` | 4-stud cube | Patched canvas. | plain colour and material |
| `CampPatch` | 4-stud cube | Green canvas patch. | plain colour and material |
| `CampLeaves` | 4-stud cube | Woven branches. | plain colour and material |
| `CampGround` | 4-stud cube | Trampled earth. | Dirt texture, tinted |
| `CampStone` | 4-stud cube | Fire-ring stone. | Cobblestone texture, tinted |
| `CampFire` | prop in one cell | Campfire. | your decor model "Campfire" |
| `CampCrate` | prop in one cell | Supply crate. | your decor model "SupplyCrate" |
| `CampBarrel` | prop in one cell | Water barrel. | your decor model "Barrel" |
| `CampFirewood` | prop in one cell | Stacked firewood. | your decor model "FirewoodPile" |
| `CampSeat` | prop in one cell | Log seat. | your decor model "WoodenBench" |
| `CampRack` | prop in one cell | Drying rack. | your decor model "WeaponRack" |
| `CampPot` | prop in one cell | Cooking pot. | your decor model "Cauldron" |
| `CampLamp` | prop in one cell | Camp lantern. | your decor model "Lantern" |
| `CampSign` | prop in one cell | Trail sign. | your decor model "Signpost" |
| `CampBasket` | prop in one cell | Basket of foraged plants. | your decor model "FlowerPot" |

## Buried Observatory (Desert, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `ObservatoryWall` | 4-stud cube | Cut sandstone ashlar. | Stone texture, tinted |
| `ObservatoryWorn` | 4-stud cube | The ashlar, cracked and worn. | Cobblestone texture, tinted |
| `ObservatoryBase` | 4-stud cube | Heavy plinth stone. | Cobblestone texture, tinted |
| `ObservatoryTrim` | 4-stud cube | Band of faded lapis glaze. | Stone texture, tinted |
| `ObservatoryFloor` | 4-stud cube | Dark star-chart floor tile. | Stone texture, tinted |
| `ObservatoryStar` | 4-stud cube | Floor tile with an inlaid gold star. | plain colour and material |
| `ObservatoryBrass` | 4-stud cube | Tarnished brass. | plain colour and material |
| `ObservatoryCopper` | 4-stud cube | Verdigris copper dome plate. | plain colour and material |
| `ObservatoryDrift` | 4-stud cube | Wind-piled sand. | Sand texture, tinted |
| `ObservatoryRubble` | 4-stud cube | Fallen masonry. | Cobblestone texture, tinted |
| `ObservatoryTelescope` | prop in one cell | The great telescope. | your decor model "Telescope" |
| `ObservatoryGlobe` | prop in one cell | Star globe. | your decor model "Globe" |
| `ObservatoryDesk` | prop in one cell | Astronomer's desk. | your decor model "Desk" |
| `ObservatoryShelf` | prop in one cell | Scroll shelf. | your decor model "Bookshelf" |
| `ObservatoryBrazier` | prop in one cell | Bronze brazier. | your decor model "Brazier" |
| `ObservatoryUrn` | prop in one cell | Clay urn. | your decor model "FlowerPot" |
| `ObservatoryTorch` | prop in one cell | Standing torch. | your decor model "StandingTorch" |
| `ObservatoryScrub` | prop in one cell | Dead desert scrub. | a few plain boxes |

## Lost Caravan (Desert, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `CaravanWagon` | 4-stud cube | Sun-bleached wagon board. | OakPlank texture, tinted |
| `CaravanWheel` | 4-stud cube | Wagon wheel and axle. | OakPlank texture, tinted |
| `CaravanCloth` | 4-stud cube | Faded red awning. | plain colour and material |
| `CaravanLinen` | 4-stud cube | Bleached wagon cover. | plain colour and material |
| `CaravanDrift` | 4-stud cube | Wind-piled sand. | Sand texture, tinted |
| `CaravanPole` | 4-stud cube | Tent pole. | BirchPlank texture, tinted |
| `CaravanBone` | 4-stud cube | Bleached bone. | plain colour and material |
| `CaravanBones` | prop in one cell | Pile of bleached bones. | a few plain boxes |
| `CaravanCrate` | prop in one cell | Trade crate. | your decor model "SupplyCrate" |
| `CaravanStrongbox` | prop in one cell | Iron-bound trade crate. | your decor model "IronCrate" |
| `CaravanBarrel` | prop in one cell | Water barrel. | your decor model "Barrel" |
| `CaravanUrn` | prop in one cell | Trade urn. | your decor model "FlowerPot" |
| `CaravanFire` | prop in one cell | Last campfire. | your decor model "Campfire" |
| `CaravanRug` | prop in one cell | Woven rug. | your decor model "Rug" |
| `CaravanScrub` | prop in one cell | Dead desert scrub. | a few plain boxes |

## Frostwatch Outpost (Snow, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `FrostwatchStone` | 4-stud cube | Frost-rimed blue-grey stone. | Cobblestone texture, tinted |
| `FrostwatchCracked` | 4-stud cube | The stone split by ice. | Stone texture, tinted |
| `FrostwatchTimber` | 4-stud cube | Black pine beam. | OakPlank texture, tinted |
| `FrostwatchPlank` | 4-stud cube | Weathered pine board. | OakPlank texture, tinted |
| `FrostwatchStake` | 4-stud cube | Palisade log. | OakPlank texture, tinted |
| `FrostwatchCap` | 4-stud cube | Settled snow. | Snow texture, tinted |
| `FrostwatchRoof` | 4-stud cube | Dark blue shingle. | Stone texture, tinted |
| `FrostwatchIce` | 4-stud cube | Solid blue ice. | plain colour and material |
| `FrostwatchBanner` | 4-stud cube | Frostwatch banner cloth. | plain colour and material |
| `FrostwatchPath` | 4-stud cube | Icy flagstone. | Stone texture, tinted |
| `FrostwatchSlit` | 4-stud cube | Iced-over arrow slit. | tinted see-through cube |
| `FrostwatchBrazier` | prop in one cell | Watch brazier. | your decor model "Brazier" |
| `FrostwatchFire` | prop in one cell | Great hearth. | your decor model "StoneFireplace" |
| `FrostwatchRack` | prop in one cell | Weapon rack. | your decor model "WeaponRack" |
| `FrostwatchArmor` | prop in one cell | Armoury crate. | your decor model "IronCrate" |
| `FrostwatchBed` | prop in one cell | Bunk. | your decor model "Bed" |
| `FrostwatchTable` | prop in one cell | Mess table. | your decor model "WoodenTable" |
| `FrostwatchBench` | prop in one cell | Mess bench. | your decor model "WoodenBench" |
| `FrostwatchBarrel` | prop in one cell | Frozen stores. | your decor model "Barrel" |
| `FrostwatchTorch` | prop in one cell | Standing torch. | your decor model "StandingTorch" |
| `FrostwatchDummy` | prop in one cell | Practice target. | your decor model "ArcheryTarget" |

## Frozen Expedition (Snow, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `ExpeditionHull` | 4-stud cube | Frost-bitten sled board. | OakPlank texture, tinted |
| `ExpeditionCabin` | 4-stud cube | Survey hut board. | OakPlank texture, tinted |
| `ExpeditionTent` | 4-stud cube | Orange expedition canvas. | plain colour and material |
| `ExpeditionTentShade` | 4-stud cube | The canvas in shadow. | plain colour and material |
| `ExpeditionCap` | 4-stud cube | Settled snow. | Snow texture, tinted |
| `ExpeditionIce` | 4-stud cube | Solid blue ice. | plain colour and material |
| `ExpeditionCairn` | 4-stud cube | Cairn stone. | Cobblestone texture, tinted |
| `ExpeditionCrate` | prop in one cell | Expedition crate. | your decor model "SupplyCrate" |
| `ExpeditionBarrel` | prop in one cell | Fuel barrel. | your decor model "Barrel" |
| `ExpeditionLamp` | prop in one cell | Dead lantern. | your decor model "Lantern" |
| `ExpeditionSign` | prop in one cell | Survey marker. | your decor model "Signpost" |
| `ExpeditionScope` | prop in one cell | Survey scope. | your decor model "Telescope" |
| `ExpeditionFirewood` | prop in one cell | Frozen firewood. | your decor model "FirewoodPile" |
| `ExpeditionSpike` | prop in one cell | Ice spikes. | a few plain boxes |

## Shattered Conservatory (Hallow, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `ConservatoryMarble` | 4-stud cube | White pearl-veined marble. | HallowedStone texture, tinted |
| `ConservatoryCracked` | 4-stud cube | The marble, cracked. | HallowedStone texture, tinted |
| `ConservatoryFrame` | 4-stud cube | Gilded window frame. | plain colour and material |
| `ConservatoryGlass` | 4-stud cube | Pale iridescent glass. | tinted see-through cube |
| `ConservatoryRoseGlass` | 4-stud cube | Rose stained glass. | tinted see-through cube |
| `ConservatoryTile` | 4-stud cube | Teal mosaic tile. | HallowedStone texture, tinted |
| `ConservatorySoil` | 4-stud cube | Planter soil. | Dirt texture, tinted |
| `ConservatoryBark` | 4-stud cube | Pearl-white bark. | BirchPlank texture, tinted |
| `ConservatoryBlossom` | 4-stud cube | Blossom canopy. | plain colour and material |
| `ConservatoryHedge` | 4-stud cube | Silver-teal hedge. | plain colour and material |
| `ConservatoryPool` | prop in one cell | Reflecting water, low in its cell. | a few plain boxes |
| `ConservatoryFlower` | prop in one cell | Moon flowers. | a few plain boxes |
| `ConservatoryCrystal` | prop in one cell | Grown crystal. | your decor model "CrystalCluster" |
| `ConservatoryFountain` | prop in one cell | Dry fountain. | your decor model "Fountain" |
| `ConservatoryLamp` | prop in one cell | Crystal lamp. | your decor model "CrystalLamp" |
| `ConservatoryFairy` | prop in one cell | Fairy lantern. | your decor model "FairyLantern" |
| `ConservatoryBench` | prop in one cell | Garden bench. | your decor model "StoneBench" |
| `ConservatoryPot` | prop in one cell | Planter. | your decor model "FlowerPot" |

## Pearl Circle (Hallow, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `PearlCircleStone` | 4-stud cube | Standing pearl stone. | HallowedStone texture, tinted |
| `PearlCircleWorn` | 4-stud cube | The stone, weathered. | HallowedStone texture, tinted |
| `PearlCirclePearl` | 4-stud cube | A great lustrous pearl block. | plain colour and material |
| `PearlCircleTile` | 4-stud cube | Moon-blue ring tile. | HallowedStone texture, tinted |
| `PearlCircleBlossom` | 4-stud cube | Creeping blossom. | plain colour and material |
| `PearlCirclePool` | prop in one cell | Moon pool, low in its cell. | a few plain boxes |
| `PearlCircleFlower` | prop in one cell | Moon flowers. | a few plain boxes |
| `PearlCircleCrystal` | prop in one cell | Grown crystal. | your decor model "CrystalCluster" |
| `PearlCircleLamp` | prop in one cell | Fairy lantern. | your decor model "FairyLantern" |

## Bone Reliquary (Crimson, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `ReliquaryBone` | 4-stud cube | Great bone. | plain colour and material |
| `ReliquaryOldBone` | 4-stud cube | Bone stained brown. | plain colour and material |
| `ReliquaryWall` | 4-stud cube | Crimson chapel stone. | CrimsonStone texture, tinted |
| `ReliquaryDark` | 4-stud cube | Near-black crimson stone. | CrimsonStone texture, tinted |
| `ReliquarySkulls` | 4-stud cube | Wall of packed skulls. | Cobblestone texture, tinted |
| `ReliquaryFloor` | 4-stud cube | Blood-dark flagstone. | Stone texture, tinted |
| `ReliquaryFlesh` | 4-stud cube | Living flesh. | plain colour and material |
| `ReliquaryHeart` | 4-stud cube | The beating relic. Bright, but not neon: neon is for lamps. | plain colour and material |
| `ReliquaryBlood` | prop in one cell | Pooled blood, low in its cell. | a few plain boxes |
| `ReliquaryBones` | prop in one cell | Pile of bones. | a few plain boxes |
| `ReliquaryCandles` | prop in one cell | Skull candle. | your decor model "SkullCandle" |
| `ReliquaryCandle` | prop in one cell | Votive candles. | your decor model "Candle" |
| `ReliquaryBrazier` | prop in one cell | Blood brazier. | your decor model "Brazier" |
| `ReliquaryGrave` | prop in one cell | Bone marker. | your decor model "Gravestone" |
| `ReliquaryCauldron` | prop in one cell | Rendering cauldron. | your decor model "Cauldron" |

## Marrow Pit (Crimson, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `MarrowPitBone` | 4-stud cube | Jutting bone. | plain colour and material |
| `MarrowPitOldBone` | 4-stud cube | Bone stained brown. | plain colour and material |
| `MarrowPitFlesh` | 4-stud cube | Flesh floor. | plain colour and material |
| `MarrowPitWall` | 4-stud cube | Pit wall. | CrimsonStone texture, tinted |
| `MarrowPitBeam` | 4-stud cube | Blood-soaked beam. | OakPlank texture, tinted |
| `MarrowPitBlood` | prop in one cell | Pooled blood, low in its cell. | a few plain boxes |
| `MarrowPitBones` | prop in one cell | Pile of bones. | a few plain boxes |
| `MarrowPitCandle` | prop in one cell | Skull candle. | your decor model "SkullCandle" |
| `MarrowPitCauldron` | prop in one cell | Marrow pot. | your decor model "Cauldron" |

## Blighted Cloister (Corruption, large)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `CloisterWall` | 4-stud cube | Violet abbey stone. | CorruptedStone texture, tinted |
| `CloisterCracked` | 4-stud cube | The stone, cracked. | CorruptedStone texture, tinted |
| `CloisterBase` | 4-stud cube | Pale ash plinth and columns, against the violet walls. | Cobblestone texture, tinted |
| `CloisterRoof` | 4-stud cube | Violet-grey roof slate. | Stone texture, tinted |
| `CloisterFloor` | 4-stud cube | Worn abbey flag. | Stone texture, tinted |
| `CloisterWindow` | 4-stud cube | Violet lancet glass. | tinted see-through cube |
| `CloisterGrowth` | 4-stud cube | Blight growth. | plain colour and material |
| `CloisterRune` | 4-stud cube | Carved blight rune, bright violet. Not neon: neon is for lamps. | plain colour and material |
| `CloisterBell` | 4-stud cube | The cracked bell. | plain colour and material |
| `CloisterSoil` | 4-stud cube | Grave soil. | CorruptedDirt texture, tinted |
| `CloisterThorn` | prop in one cell | Blight thorns. | a few plain boxes |
| `CloisterGrave` | prop in one cell | Monk's grave. | your decor model "Gravestone" |
| `CloisterCandles` | prop in one cell | Candles. | your decor model "Candle" |
| `CloisterSkull` | prop in one cell | Skull candle. | your decor model "SkullCandle" |
| `CloisterPew` | prop in one cell | Pew. | your decor model "WoodenBench" |
| `CloisterShelf` | prop in one cell | Scriptorium shelf. | your decor model "PotionShelf" |
| `CloisterCauldron` | prop in one cell | Blight font. | your decor model "Cauldron" |
| `CloisterBrazier` | prop in one cell | Brazier. | your decor model "Brazier" |

## Cultist Waystones (Corruption, small)

| Id | Make | What it is | Placeholder now |
| --- | --- | --- | --- |
| `WaystoneStone` | 4-stud cube | Waystone. | CorruptedStone texture, tinted |
| `WaystoneDark` | 4-stud cube | Waystone, darker. | Stone texture, tinted |
| `WaystoneRune` | 4-stud cube | Carved waystone rune, bright violet. Not neon: neon is for lamps. | plain colour and material |
| `WaystoneFloor` | 4-stud cube | Ritual paving. | Cobblestone texture, tinted |
| `WaystoneGrowth` | 4-stud cube | Blight growth. | plain colour and material |
| `WaystoneCloth` | 4-stud cube | Cult cloth. | plain colour and material |
| `WaystonePost` | 4-stud cube | Cult post. | OakPlank texture, tinted |
| `WaystoneThorn` | prop in one cell | Blight thorns. | a few plain boxes |
| `WaystoneCandles` | prop in one cell | Ritual candles. | your decor model "Candle" |
| `WaystoneSkull` | prop in one cell | Skull candle. | your decor model "SkullCandle" |
| `WaystoneCauldron` | prop in one cell | Ritual pot. | your decor model "Cauldron" |
