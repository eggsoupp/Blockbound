# Biome altars: a small stone pedestal with a glowing globe on top. Placed on
# an island, an altar turns that island's sky and light to its biome (see
# DecorCatalog kind "altar"). The pedestal is the biome's own stone; the globe
# is the biome's colour, with a darker swirl so it reads as a globe and not a
# flat ball of light.
use strict; use warnings;
use VoxLib; use DecorKit;

# Globe palettes: deep, bright, swirl. All three glow. Neon under the game's
# bloom turns any pale colour white, so even the pastel biomes keep their
# globes saturated.
my %GLOBE = (
	Crimson    => [ 'c41e2a', 'ff4a3d', '8a1020' ],
	Corruption => [ '7d3ad0', 'b47cff', '4f2290' ],
	Hallow     => [ 'e04eb8', 'ff7ad6', '38b8e8' ],
	Snow       => [ '3a96e0', '6cc4ff', '2468b8' ],
	Desert     => [ 'f39a1e', 'ffd36a', 'c06a10' ],
);

# altar_piece(Id, biome, body texture, top texture, trim texture, light hex)
sub altar_piece {
	my ($id, $biome, $bodyTex, $topTex, $trimTex, $lightHex) = @_;
	piece($id, sub {
		my $stone = tex($bodyTex);
		my $dark = tex($bodyTex, 0.82);
		my $top = tex($topTex);
		my $trim = tex($trimTex);

		my ($deep, $bright, $swirl) = map { DecorKit::hex2rgb($_) } @{ $GLOBE{$biome} };
		my $g0 = glow("${biome}GlobeDeep" => @$deep);
		my $g1 = glow("${biome}GlobeBright" => @$bright);
		my $sw = glow("${biome}GlobeSwirl" => @$swirl);

		# The globe first: the cradle and capital below overwrite its bottom,
		# so it sits down into them. Patches of a darker shade, three voxels
		# a cell, give it a marbled surface (single dark voxels read as
		# specks floating on it).
		my ($cx, $cy, $cz, $r) = (-0.5, 12.3, -0.5, 3.6);
		ell($cx, $cy, $cz, $r, $r, $r, sub {
			my ($x, $y, $z) = @_;
			return $sw if VoxLib::cellnoise($x, $y, $z, 3, 17) < 0.3;
			# Brighter toward the top, speckled like the block textures.
			my $lift = ($y - $cy) / $r;
			return VoxLib::cellnoise($x, $y, $z, 2, 31) < 0.45 + $lift * 0.35 ? $g1 : $g0;
		});

		# Plinth: two tiers, corners cut.
		box(-6, 0, -6, 5, 0, 5, $dark);
		box(-6, 1, -6, 5, 1, 5, $top);
		box(-5, 2, -5, 4, 2, 4, $stone);
		cutting(sub {
			for my $x (-6, 5) { for my $z (-6, 5) { box($x, 0, $z, $x, 1, $z, 'x') } }
			for my $x (-5, 4) { for my $z (-5, 4) { box($x, 2, $z, $x, 2, $z, 'x') } }
		});

		# Column, chamfered, with a band of trim.
		box(-3, 3, -3, 2, 8, 2, $stone);
		cutting(sub {
			for my $x (-3, 2) { for my $z (-3, 2) { box($x, 3, $z, $x, 8, $z, 'x') } }
		});
		box(-3, 5, -2, 2, 5, 1, $trim);
		box(-2, 5, -3, 1, 5, 2, $trim);

		# Capital.
		box(-4, 9, -4, 3, 9, 3, $top);
		cutting(sub {
			for my $x (-4, 3) { for my $z (-4, 3) { box($x, 9, $z, $x, 9, $z, 'x') } }
		});

		# Cradle: a trim ring the globe rests in, four prongs up its sides.
		cyl('y', -0.5, -0.5, 3.3, 10, 10, $trim, inner => 2.2);
		for my $p ([ -4, -4 ], [ 3, -4 ], [ -4, 3 ], [ 3, 3 ]) {
			my ($x, $z) = @$p;
			my ($ix, $iz) = ($x < 0 ? $x + 1 : $x - 1, $z < 0 ? $z + 1 : $z - 1);
			box($ix, 10, $iz, $ix, 11, $iz, $trim);
		}

		glowlight(0, 3.1, 0, 14, $lightHex);
	});
}

altar_piece('CrimsonAltar',    'Crimson',    'crimson_stone',   'crimson_stone',   'bone',       'ff4a3d');
altar_piece('CorruptionAltar', 'Corruption', 'corrupted_stone', 'corrupted_stone', 'iron_dark',  'a86cff');
altar_piece('HallowAltar',     'Hallow',     'hallowed_stone',  'hallowed_stone',  'gold',       'ff9ae6');
altar_piece('SnowAltar',       'Snow',       'stone_bricks',    'snow',            'iron',       '9adcff');
altar_piece('DesertAltar',     'Desert',     'sandstone',       'sandstone_top',   'gold',       'ffc04a');

1;
