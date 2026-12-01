# Tier tools made by recolouring a cozy-pack texture.
#
# The cozy pack ships each tool in a few tiers (wooden, rusted, steel, golden)
# that share one mesh per shape. The tiers the pack has no colour for are its
# texture with the colours swapped, worn on the in-game tool of that shape
# (a clone of its Tool in ReplicatedStorage.Tools, TextureID replaced), so a
# Stone Pickaxe is the Wood Pickaxe exactly, only grey.
#
# Each texture is a handful of flat colours, so a recolour is a lookup:
# every pixel of a listed colour becomes the new one, the rest stay (wraps,
# outlines, grips). Sources are copies of the pack's Textures/*.png in
# source/. Colours come from the game's own palettes: the Stone/Cobblestone
# block textures and the icon ramps in assets/item-icons/source/icons.txt.
#
#   powershell -File recolor.ps1
#
# Writes <Item>.png next to this script; README.md has the uploaded ids.

Add-Type -AssemblyName System.Drawing

# Wooden pickaxe: three tans (head), one brown (handle).
$pickLight = '194,153,97'; $pickMid = '176,140,92'; $pickDark = '141,114,80'; $pickHandle = '69,44,27'
# Wooden sword: three tans (blade), one brown (guard and grip).
$swordLight = '207,159,94'; $swordMid = '194,153,97'; $swordDark = '176,140,92'
# Steel sword: three greys (blade).
$steelLight = '171,167,163'; $steelMid = '152,144,140'; $steelDark = '132,125,122'
# Steel hammer: three greys (head).
$hammerLight = '173,164,163'; $hammerMid = '145,137,135'; $hammerDark = '116,108,106'
# Wooden axe: three tans (head), one brown (haft); the rest is binding.
$axeLight = '207,159,94'; $axeMid = '176,138,90'; $axeDark = '176,140,92'

$jobs = @(
	# Stone block a6a5a5 / 8c8b8b, cobblestone 635f5a: darker and flatter than
	# the steel (Iron) tier, so the two never read as one.
	@{ Item = 'StonePickaxe'; Source = 'woodenPickaxe'; Map = @{ $pickLight = '150,149,147'; $pickMid = '127,125,122'; $pickDark = '99,95,90' } }
	@{ Item = 'MythrilPickaxe'; Source = 'woodenPickaxe'; Map = @{ $pickLight = '111,224,178'; $pickMid = '53,179,138'; $pickDark = '31,122,98'; $pickHandle = '38,50,56' } }
	@{ Item = 'VoidPickaxe'; Source = 'woodenPickaxe'; Map = @{ $pickLight = '160,112,230'; $pickMid = '106,54,176'; $pickDark = '61,29,107'; $pickHandle = '34,20,48' } }
	# Frost head on a gold haft.
	@{ Item = 'SkybreakerPick'; Source = 'woodenPickaxe'; Map = @{ $pickLight = '200,236,255'; $pickMid = '138,200,240'; $pickDark = '74,138,192'; $pickHandle = '190,140,40' } }

	# The Wood Axe (cozy woodenAxe) with the Stone Pickaxe's greys on the head.
	@{ Item = 'StoneAxe'; Source = 'woodenAxe'; Map = @{ $axeLight = '150,149,147'; $axeMid = '127,125,122'; $axeDark = '99,95,90' } }

	@{ Item = 'StoneSword'; Source = 'woodenSword'; Map = @{ $swordLight = '150,149,147'; $swordMid = '127,125,122'; $swordDark = '99,95,90' } }
	@{ Item = 'MythrilSword'; Source = 'steelSword'; Map = @{ $steelLight = '120,228,190'; $steelMid = '78,200,160'; $steelDark = '48,160,124' } }
	# The dark sword's magentas pushed to the void ramp: bluer, with a pale edge.
	@{ Item = 'VoidReaver'; Source = 'darkSword'; Map = @{ '134,68,149' = '160,112,230'; '96,13,117' = '106,54,176'; '75,16,64' = '61,29,107'; '67,29,80' = '52,26,92'; '52,22,64' = '36,18,66'; '32,11,46' = '26,11,46' } }
	# Magma ramp on the head: a hammer that looks hot.
	@{ Item = 'FlameHammer'; Source = 'steelHammer'; Map = @{ $hammerLight = '255,170,64'; $hammerMid = '240,110,36'; $hammerDark = '190,58,24' } }
)

foreach ($job in $jobs) {
	$image = [System.Drawing.Bitmap]::FromFile((Join-Path $PSScriptRoot "source\$($job.Source).png"))
	try {
		$out = New-Object System.Drawing.Bitmap $image.Width, $image.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
		$changed = 0
		for ($y = 0; $y -lt $image.Height; $y++) {
			for ($x = 0; $x -lt $image.Width; $x++) {
				$c = $image.GetPixel($x, $y)
				$key = "$($c.R),$($c.G),$($c.B)"
				if ($c.A -gt 0 -and $job.Map.ContainsKey($key)) {
					$rgb = $job.Map[$key].Split(',')
					$c = [System.Drawing.Color]::FromArgb($c.A, [int]$rgb[0], [int]$rgb[1], [int]$rgb[2])
					$changed++
				}
				$out.SetPixel($x, $y, $c)
			}
		}
		$path = Join-Path $PSScriptRoot "$($job.Item).png"
		$out.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
		$out.Dispose()
		"$($job.Item) <- $($job.Source): $changed pixels recoloured"
	} finally {
		$image.Dispose()
	}
}
