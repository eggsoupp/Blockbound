# The Shopkeeper's stall: the merchant's stall's honest cousin. An oak
# booth under a forest-green and cream striped canopy, the counter piled
# with what he buys and sells - a crate of coal, a crate of copper ore,
# bundled herbs, a ledger and stacks of coins - sacks and barrels on the
# shelves behind, amber lanterns, and a sign with a gold coin. The
# Shopkeeper stands at the ShopkeeperSpot anchor, behind the counter.
use strict; use warnings;
use VoxLib; use DecorKit; use VillageKit;

asset('ShopkeeperStall', sub {
	my $oak = tex('oak_plank');
	my $dark = tex('oak_plank', 0.55);
	my $mid = tex('oak_plank', 0.75);
	my $robe = tex('forest');
	my $rdark = tex('forest_dk');
	my $cream = tex('cream');
	my $copper = tex('copper');
	my $dcopper = tex('copper', 0.7);
	my $gold = tex('gold');
	my $dgold = tex('gold', 0.72);
	my $amber = tex('amberglow');
	my $iron = tex('iron_dark');
	my $coal = tex('coal_bed');
	my $paper = tex('paper');
	my $leather = tex('leather', 0.7);
	my $sack = tex('sack');
	my $straw = tex('straw');
	my $herb = tex('moss');
	my $cob = tex('cobblestone');
	my $glass = tex('glass_grn');

	# ------------------------------------------------------------ counter
	box(-22, 0, -16, 21, 11, -11, $dark);
	box(-23, 12, -17, 22, 12, -10, $oak);
	# A green drape with copper fringe and a coin emblem.
	box(-21, 3, -17, 20, 11, -17, $robe);
	for my $x (-21 .. 20) { box($x, 2, -17, $x, 2, -17, $copper) if $x % 2 == 0 }
	box(-21, 11, -18, 20, 11, -18, $copper);
	for my $y (4 .. 10) {
		my $w = int(3.3 - abs($y - 7) * 0.55);
		box(-1 - $w, $y, -18, $w, $y, -18, $gold);
	}
	box(-1, 5, -19, 0, 9, -19, $dgold);

	# ------------------------------------------------------------ shelves
	part('Shelves', undef, [ 0, 0, 0 ]);
	box(-22, 0, 15, 21, 36, 16, $mid);
	box(-22, 0, 11, -21, 36, 16, $dark);
	box(20, 0, 11, 21, 36, 16, $dark);
	for my $y (9, 19, 29) { box(-21, $y, 11, 20, $y, 14, $oak) }
	# Sacks, crates and jars along the shelves.
	for my $row (0 .. 2) {
		my $y = 10 + $row * 10;
		my $k = $row;
		for (my $x = -19; $x <= 16; $x += 6) {
			my $kind = $k++ % 4;
			if ($kind == 0) {
				ell($x + 1.5, $y + 2.5, 12.5, 2.0, 2.6, 1.6, $sack);
				box($x + 1, $y + 5, 12, $x + 2, $y + 5, 13, $straw);
			} elsif ($kind == 1) {
				box($x, $y, 12, $x + 3, $y + 3, 13, $mid);
				box($x, $y + 3, 12, $x + 3, $y + 3, 13, $coal);
			} elsif ($kind == 2) {
				box($x, $y, 12, $x + 2, $y + 4, 13, $glass);
				box($x + 1, $y + 5, 12, $x + 1, $y + 5, 13, solid(cork => 156, 112, 66));
			} else {
				box($x, $y, 12, $x + 3, $y + 2, 13, $dcopper);
				box($x + 1, $y + 3, 12, $x + 2, $y + 3, 13, $copper);
			}
		}
	}

	# ------------------------------------------------------------ wares
	part('Wares', undef, [ 0, 0, 0 ]);
	hitbox('Wares', 'none');
	# A crate of coal and a crate of copper ore.
	for my $c ([ -19, $coal ], [ -12, $copper ]) {
		my ($x, $top) = @$c;
		box($x, 13, -16, $x + 5, 16, -12, $mid);
		box($x, 16, -16, $x + 5, 16, -16, $dark);
		box($x + 1, 17, -15, $x + 4, 17, -13, $top);
		box($x + 2, 18, -14, $x + 3, 18, -14, $top);
	}
	# Bundled herbs.
	box(-4, 13, -15, -1, 14, -13, $herb);
	box(-3, 15, -14, -2, 16, -14, $herb);
	box(-4, 14, -14, -1, 14, -14, $straw);
	# The ledger, open, with a quill.
	box(2, 13, -15, 8, 13, -12, $leather);
	box(3, 14, -15, 7, 14, -12, $paper);
	box(5, 14, -15, 5, 14, -12, $leather);
	box(8, 15, -13, 8, 18, -13, $cream);
	# Stacks of coins.
	for my $s ([ 12, 3 ], [ 14, 5 ], [ 16, 2 ]) {
		my ($x, $h) = @$s;
		box($x, 13, -14, $x + 1, 12 + $h, -13, $gold);
	}
	box(18, 13, -15, 19, 13, -12, $dgold);

	# ------------------------------------------------------------ frame
	part('Frame', undef, [ 0, 0, 0 ]);
	hitbox('Frame', 'precise');
	for my $x (-25, 22) {
		box($x, 0, -17, $x + 2, 40, -15, $dark);
		box($x, 0, 15, $x + 2, 45, 17, $dark);
		box($x - 1, 0, -18, $x + 3, 1, -14, $cob);
		box($x - 1, 0, 14, $x + 3, 1, 18, $cob);
		box($x, 38, -15, $x + 2, 39, 15, $dark);
	}
	# A barrel by each post.
	for my $x (-29, 27) {
		cyl('y', $x, -13, 2.6, 0, 9, $mid);
		for my $y (1, 7) { ring($x, -13, 2.0, 2.8, $y, $y, $iron) }
	}

	# ------------------------------------------------------------ canopy
	part('Canopy', undef, [ 0, 0, 0 ]);
	hitbox('Canopy', 'box');
	for my $z (-21 .. 18) {
		my $y = 41 + int(($z + 21) * 6 / 39);
		my $c = (int(($z + 21) / 4) % 2) ? $cream : $robe;
		box(-27, $y, $z, 26, $y, $z, $c);
		box(-27, $y, $z, -27, $y, $z, $copper);
		box(26, $y, $z, 26, $y, $z, $copper);
	}
	# Scalloped valance.
	for my $x (-27 .. 26) {
		my $len = (($x + 27) % 4 < 2) ? 4 : 2;
		box($x, 41 - $len, -21, $x, 40, -21, (int(($x + 27) / 4) % 2) ? $cream : $robe);
	}
	box(-27, 41, -22, 26, 41, -22, $copper);

	# ------------------------------------------------------------ lanterns, herbs, coins
	part('Hangings', undef, [ 0, 0, 0 ]);
	hitbox('Hangings', 'none');
	neon('Hangings');
	for my $x (-18, 17) {
		box($x, 37, -14, $x, 41, -14, $iron);
		box($x - 2, 31, -16, $x + 2, 31, -12, $iron);
		box($x - 2, 36, -16, $x + 2, 36, -12, $iron);
		box($x - 1, 32, -15, $x + 1, 35, -13, $amber);
		box($x - 2, 32, -16, $x - 2, 35, -16, $iron); box($x + 2, 32, -12, $x + 2, 35, -12, $iron);
		box($x + 2, 32, -16, $x + 2, 35, -16, $iron); box($x - 2, 32, -12, $x - 2, 35, -12, $iron);
	}
	glowlight(-4.25, 8.5, -3.5, 12, 'ffb85a');
	glowlight(4.5, 8.5, -3.5, 12, 'ffb85a');
	for my $x (-9, -2, 6) {
		box($x, 37, -8, $x, 42, -8, $straw);
		box($x - 1, 33, -9, $x + 1, 36, -7, $herb);
	}
	# A string of copper coins.
	for my $x (-20 .. 19) {
		my $y = 38 - int(abs($x) / 7);
		box($x, $y, -19, $x, $y, -19, $dcopper) if $x % 3 == 0;
		box($x, $y - 1, -19, $x, $y - 1, -19, $copper) if $x % 6 == 0;
	}

	# ------------------------------------------------------------ sign
	part('Sign', undef, [ 0, 0, 0 ]);
	hitbox('Sign', 'none');
	box(-12, 42, -21, -11, 47, -20, $dark);
	box(10, 42, -21, 11, 47, -20, $dark);
	box(-14, 47, -21, 13, 56, -20, $dark);
	box(-13, 48, -22, 12, 55, -22, $rdark);
	# A big gold coin between two little stacks.
	for my $x (-4 .. 3) {
		for my $y (48 .. 55) {
			my ($dx, $dy) = ($x + 0.5, $y - 51.5);
			next if $dx * $dx + $dy * $dy > 13;
			box($x, $y, -23, $x, $y, -23, ($dx * $dx + $dy * $dy > 7) ? $dgold : $gold);
		}
	}
	box(-1, 50, -24, 0, 53, -24, $dgold);
	for my $s ([ -10, 3 ], [ 8, 2 ], [ 10, 4 ]) {
		my ($x, $h) = @$s;
		box($x, 49, -23, $x + 1, 48 + $h, -23, $gold);
	}

	anchor('ShopkeeperSpot', 0, 0, 0.5);
});
1;
