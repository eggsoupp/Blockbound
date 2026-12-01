# The crafting stations. Each fills one 4-stud cell, sits on its floor and
# faces whoever places it (front +Z). All are mirror images left to right:
# tools lie front to back so they can sit on the middle line.
use strict; use warnings;
use VoxLib; use DecorKit;

# A box and its mirror image across the middle line (x -> -1-x).
sub pair {
	my ($x0, $y0, $z0, $x1, $y1, $z1, $c) = @_;
	box($x0, $y0, $z0, $x1, $y1, $z1, $c);
	box(-1 - $x1, $y0, $z0, -1 - $x0, $y1, $z1, $c);
}

# Four legs, 2x2, at the corners of x -8..7, z zb..zf.
sub legs {
	my ($y0, $y1, $zb, $zf, $c) = @_;
	for my $z ($zb, $zf - 1) { pair(-8, $y0, $z, -7, $y1, $z + 1, $c) }
}

# A hammer lying front to back on the middle line, head at the back.
sub hammer {
	my ($y, $zHead, $zEnd) = @_;
	box(-1, $y, $zHead + 2, 0, $y, $zEnd, tex('birch_plank', 0.9));
	box(-1, $y, $zEnd, 0, $y, $zEnd, tex('leather'));
	box(-3, $y, $zHead, 2, $y + 1, $zHead + 1, tex('iron'));
	box(-3, $y + 1, $zHead, -3, $y + 1, $zHead + 1, tex('iron_dark'));
	box(2, $y + 1, $zHead, 2, $y + 1, $zHead + 1, tex('iron_dark'));
}

piece('CraftingTable', sub {
	my $oak = tex('oak_plank');
	my $dark = tex('oak_plank', 0.62);
	my $iron = tex('iron_dark');
	legs(0, 10, -8, 7, $dark);
	# Stretchers low down, and a shelf on them with two bundles of boards.
	for my $z (-7, 6) { box(-6, 2, $z, 5, 2, $z, $dark) }
	pair(-7, 2, -6, -7, 2, 5, $dark);
	box(-6, 3, -6, 5, 3, 5, $oak);
	for my $s ([ -5, -2 ]) {
		pair($s->[0], 4, -4, $s->[1], 5, 3, tex('birch_plank'));
		pair($s->[0], 6, -3, $s->[1], 6, 2, tex('birch_plank', 0.85));
	}
	# Apron under the top, set back a voxel, with a drawer in the middle.
	box(-6, 8, 6, 5, 10, 6, $dark);
	box(-6, 8, -7, 5, 10, -7, $dark);
	pair(-7, 8, -6, -7, 10, 5, $dark);
	box(-3, 8, 7, 2, 10, 7, $oak);
	box(-1, 9, 7, 0, 9, 7, tex('gold'));
	# The top: two boards thick, a dark border and a three-by-three grid.
	box(-8, 11, -8, 7, 12, 7, $oak);
	painting(sub {
		box(-8, 12, -8, 7, 12, -8, $dark); box(-8, 12, 7, 7, 12, 7, $dark);
		pair(-8, 12, -8, -8, 12, 7, $dark);
		pair(-3, 12, -7, -3, 12, 6, $dark);
		box(-7, 12, -3, 6, 12, -3, $dark); box(-7, 12, 2, 6, 12, 2, $dark);
		box(-8, 11, -8, 7, 11, 7, $dark);
	});
	# Iron corner brackets on the top's edge.
	for my $z (-8, 7) { pair(-8, 11, $z, -6, 12, $z, $iron) }
	pair(-8, 11, -7, -8, 12, -6, $iron); pair(-8, 11, 5, -8, 12, 6, $iron);
	hammer(13, -5, 4);
});

piece('Furnace', sub {
	my $brick = tex('soot_brick');
	my $cob = tex('cobblestone');
	my $iron = tex('iron_dark');
	box(-8, 0, -8, 7, 1, 7, $cob);				# plinth
	box(-7, 2, -7, 6, 11, 6, $brick);			# body
	for my $z (-8, 6) { pair(-8, 0, $z, -7, 12, $z + 1, $cob) }	# corner pillars
	box(-8, 12, -8, 7, 12, 7, $cob);			# cap
	box(-7, 12, -7, 6, 12, 6, tex('stone'));
	# Chimney stack at the back, open on top.
	box(-3, 13, -6, 2, 15, -1, $brick);
	box(-4, 13, -7, 3, 13, 0, $cob);
	cutting(sub { box(-2, 14, -5, 1, 15, -2, 'x') });
	box(-2, 13, -5, 1, 13, -2, tex('coal_bed'));
	# The mouth: an arch three deep with coals and a glowing ember bed.
	cutting(sub { box(-4, 3, 4, 3, 7, 6, 'x'); box(-3, 8, 4, 2, 8, 6, 'x') });
	box(-4, 3, 3, 3, 8, 3, tex('coal_bed'));
	box(-4, 3, 4, 3, 3, 5, tex('ember'));
	pair(-3, 4, 4, -3, 4, 4, tex('coal_bed'));
	box(-1, 4, 4, 0, 4, 4, tex('ember'));
	# Iron frame round the mouth, a sill and a grate across its foot.
	pair(-5, 2, 7, -5, 9, 7, $iron);
	box(-5, 9, 7, 4, 9, 7, $iron);
	box(-5, 2, 7, 4, 2, 7, $iron);
	pair(-3, 3, 7, -3, 5, 7, $iron);
	box(-1, 3, 7, 0, 5, 7, $iron);
	box(-4, 5, 7, 3, 5, 7, $iron);
	# Vents on the sides.
	for my $y (5, 8) { pair(-8, $y, -3, -8, $y, 2, $iron) }
	glowlight(0, 1.1, 1.25, 12, 'ff8a3a');
});

piece('Anvil', sub {
	my $bark = tex('bark');
	my $iron = tex('iron_dark');
	my $face = tex('iron');
	# The stump, end grain on top.
	cyl('y', -0.5, -0.5, 6.2, 0, 5, $bark);
	cyl('y', -0.5, -0.5, 7.0, 0, 0, $bark);
	cyl('y', -0.5, -0.5, 6.2, 6, 6, tex('oak_plank'));
	cyl('y', -0.5, -0.5, 3.4, 6, 6, tex('oak_plank', 0.8), inner => 2.4);
	# A double-horned anvil: feet, waist, face, a horn to each side.
	box(-5, 7, -4, 4, 7, 3, $iron);
	box(-4, 8, -3, 3, 8, 2, $iron);
	box(-3, 9, -2, 2, 10, 1, $iron);
	box(-5, 11, -3, 4, 13, 2, $iron);
	box(-5, 13, -3, 4, 13, 2, $face);
	pair(5, 11, -2, 5, 13, 1, $iron);
	pair(6, 12, -2, 6, 13, 1, $iron);
	pair(7, 13, -1, 7, 13, 0, $iron);
	painting(sub { pair(5, 13, -2, 6, 13, 1, $face) });
	box(-1, 13, -3, 0, 13, -3, solid(hardyHole => 30, 30, 34));
	hammer(14, -2, 5);
});

piece('AlchemyBench', sub {
	my $wood = tex('oak_plank', 0.82);
	my $dark = tex('oak_plank', 0.55);
	legs(0, 8, -8, 7, $dark);
	box(-8, 9, -8, 7, 9, 7, $wood);				# table top
	painting(sub { box(-8, 9, 7, 7, 9, 7, $dark); box(-8, 9, -8, 7, 9, -8, $dark) });
	# Apron with two drawers, gold pulls.
	box(-6, 7, 6, 5, 8, 6, $dark);
	pair(-6, 7, 7, -1, 8, 7, $wood);
	pair(-4, 7, 7, -3, 7, 7, tex('gold'));
	box(-1, 7, 7, 0, 8, 7, $dark);
	# Lower shelf with two sacks of herbs.
	box(-7, 2, -7, 6, 2, 6, $dark);
	for my $s (-1, 1) { ell($s > 0 ? 3 : -4, 4.5, 0, 2.6, 2.4, 2.8, tex('sack')) }
	pair(-5, 6, -1, -3, 6, 0, tex('green_cloth'));
	# Back shelf: two uprights, two boards, bottles in mirrored pairs.
	pair(-8, 10, -8, -7, 15, -7, $dark);
	box(-6, 10, -8, 5, 15, -8, $dark);
	box(-6, 13, -7, 5, 13, -6, $wood);
	pair(-8, 15, -8, -7, 15, -6, $wood);
	# Tall bottles below the board, squat jars and scrolls on it.
	for my $b ([ -6, 'flask_blue' ], [ -3, 'flask_red' ]) {
		pair($b->[0], 10, -7, $b->[0] + 1, 11, -6, tex($b->[1]));
		pair($b->[0], 12, -7, $b->[0], 12, -7, tex('cork'));
	}
	pair(-6, 14, -7, -5, 14, -6, tex('flask_gold'));
	pair(-6, 15, -7, -6, 15, -7, tex('cork'));
	cap([ -3, 14, -7 ], [ -1, 14, -7 ], 0.6, 0.6, tex('paper'));
	cap([ 0, 14, -7 ], [ 2, 14, -7 ], 0.6, 0.6, tex('paper'));
	# A round flask in the middle, see-through glass round the liquid.
	part('Glass', 'Body', [ 0, 0, 0 ], 'Glass');
	ell(-0.5, 12.5, 1.5, 2.6, 2.6, 2.6, solid(flaskGlass => 196, 232, 236));
	box(-1, 15, 1, 0, 15, 2, solid(flaskGlass => 196, 232, 236));
	use_part('Body');
	ell(-0.5, 12, 1.5, 1.7, 1.7, 1.7, tex('potion'));
	box(-1, 10, 1, 0, 10, 2, tex('potion'));
	# Two small flasks to the sides.
	pair(-6, 10, 2, -5, 11, 3, tex('flask_blue'));
	pair(-6, 12, 2, -5, 12, 3, solid(flaskGlass => 196, 232, 236));
	pair(-6, 13, 2, -5, 13, 3, tex('cork'));
	glowlight(0, 3.1, 0.4, 8, '7aff6a');
});

piece('ArcaneForge', sub {
	my $obs = tex('obsidian');
	my $gold = tex('gold');
	my $rune = tex('rune');
	# Stepped plinth with its corners cut.
	box(-8, 0, -8, 7, 1, 7, $obs);
	cutting(sub { for my $z (-8, 7) { pair(-8, 0, $z, -8, 1, $z, 'x') } });
	box(-6, 2, -6, 5, 3, 5, $obs);
	painting(sub { box(-8, 1, -8, 7, 1, 7, tex('obsidian', 1.25)) });
	# Carved runes on the plinth's four faces (lit only by the crystal).
	for my $x (-6, -3, 2, 5) { box($x, 0, 7, $x, 0, 7, $rune); box($x, 0, -8, $x, 0, -8, $rune) }
	for my $z (-6, -3, 2, 5) { pair(-8, 0, $z, -8, 0, $z, $rune) }
	# The column and the bowl it holds up.
	box(-3, 4, -3, 2, 7, 2, $obs);
	painting(sub {
		for my $z (-3, 2) { pair(-2, 5, $z, -2, 6, $z, $rune) }
		for my $z (-2, 1) { pair(-3, 5, $z, -3, 6, $z, $rune) }
	});
	box(-5, 8, -5, 4, 8, 4, $obs);
	box(-6, 9, -6, 5, 9, 5, $gold);
	cutting(sub { box(-4, 9, -4, 3, 9, 3, 'x') });
	box(-4, 8, -4, 3, 8, 3, tex('coal_bed'));
	# Four gold prongs curling in round the crystal: stepped 2x2 blocks, so
	# they read as solid metal, not a dotted diagonal. Drawn in the back-left
	# quarter and mirrored into the other three.
	for my $b ([ -6, 10, -6, -5, 12, -5 ], [ -5, 13, -5, -4, 13, -4 ], [ -4, 14, -4, -3, 14, -3 ], [ -3, 15, -3, -3, 15, -3 ]) {
		my ($x0, $y0, $z0, $x1, $y1, $z1) = @$b;
		pair($x0, $y0, $z0, $x1, $y1, $z1, $gold);
		pair($x0, $y0, -1 - $z1, $x1, $y1, -1 - $z0, $gold);
	}
	# The crystal: a long octahedron floating over the bowl.
	my $crystal = tex('amethyst');
	for my $y (9 .. 15) {
		my $r = 2.6 - abs($y - 12) * 0.75;
		next if $r < 0.4;
		for my $x (-4 .. 3) {
			for my $z (-4 .. 3) {
				box($x, $y, $z, $x, $y, $z, $crystal) if abs($x + 0.5) + abs($z + 0.5) <= $r + 0.6;
			}
		}
	}
	glowlight(0, 3.1, -0.125, 16, 'b070ff');
});

piece('EnchantingTable', sub {
	my $obs = tex('obsidian');
	my $gold = tex('gold');
	my $gem = solid(sapphire => 60, 110, 230);
	# Base: a plinth and a body of dark stone, a gold seal on the front.
	box(-8, 0, -8, 7, 1, 7, $obs);
	box(-7, 2, -7, 6, 9, 6, $obs);
	for my $z (-8, 6) { pair(-8, 0, $z, -7, 9, $z + 1, tex('obsidian', 1.3)) }
	for my $face (6, -7) {
		painting(sub {
			for my $x (-7 .. 6) {
				for my $y (2 .. 9) {
					my $d = sqrt(($x + 0.5)**2 + ($y - 5.5)**2);
					box($x, $y, $face, $x, $y, $face, $gold) if abs($d - 3.1) < 0.55;
				}
			}
		});
	}
	box(-1, 5, 7, 0, 6, 7, $gem);
	box(-1, 5, -8, 0, 6, -8, $gem);
	pair(-8, 9, 7, -8, 9, 7, $gem);
	pair(-8, 9, -8, -8, 9, -8, $gem);
	# A red cloth over the top, edged in gold, hanging down the front.
	box(-8, 10, -8, 7, 10, 7, tex('red_cloth'));
	painting(sub {
		box(-8, 10, -8, 7, 10, -8, $gold); box(-8, 10, 7, 7, 10, 7, $gold);
		pair(-8, 10, -8, -8, 10, 7, $gold);
	});
	box(-3, 8, 7, 2, 9, 7, tex('red_cloth'));
	box(-2, 7, 7, 1, 7, 7, $gold);
	# The open book: covers, two pages curling up from a sunk spine, lines
	# of text.
	box(-6, 11, -3, 5, 11, 2, tex('leather'));
	pair(-6, 12, -3, -6, 12, 2, tex('leather'));
	pair(-5, 12, -2, -1, 12, 1, tex('paper'));
	pair(-3, 13, -2, -2, 13, 1, tex('paper'));
	box(-1, 12, -2, 0, 12, 1, tex('paper', 0.78));
	painting(sub { for my $z (-1, 1) { pair(-5, 12, $z, -4, 12, $z, tex('paper', 0.72)) } });
	box(-1, 11, 3, 0, 11, 4, tex('red_cloth', 0.85));	# ribbon
	# Candles at the back corners.
	for my $z (-7) {
		pair(-7, 11, $z, -6, 13, $z + 1, tex('wax'));
		pair(-7, 14, $z, -7, 14, $z, solid(wick => 40, 34, 30));
		pair(-7, 15, $z, -7, 15, $z, glow(candleGlow => 255, 200, 110));
	}
	glowlight(0, 3.7, -1.5, 10, 'ffc070');
});

1;
