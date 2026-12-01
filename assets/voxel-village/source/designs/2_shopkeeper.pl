# The Shopkeeper: the merchant's earthier cousin. A stout trader in a
# forest-green hooded robe trimmed in copper, a leather apron and a rust
# scarf, a bushy grey beard under the hood and amber spectacles glinting out
# of its shadow. He holds a brass balance scale up in his right hand and a
# fat coin pouch in his left; a pack of wares rides on his back.
#
# Rig (pivots in voxel index space; Body is the root, at the hips):
#   Body (robe) -> Torso -> Head
#                        -> RightArm -> Scale
#                        -> LeftArm  -> Pouch
#               -> Pack
use strict; use warnings;
use VoxLib; use DecorKit; use VillageKit;

my $m = asset('Shopkeeper', sub {
	my $robe = tex('forest');
	my $dark = tex('forest_dk');
	my $cream = tex('cream');
	my $copper = tex('copper');
	my $dcopper = tex('copper', 0.7);
	my $gold = tex('gold');
	my $brass = tex('brass');
	my $leather = tex('leather', 0.75);
	my $dleather = tex('leather', 0.55);
	my $scarf = tex('red_cloth', 0.62);
	my $skin = tex('skin');
	my $beard = tex('beard');
	my $amber = tex('amberglow');
	my $canvas = tex('canvas', 0.8);
	my $iron = tex('iron_dark');

	# ------------------------------------------------------------ Body: robe
	for my $y (0 .. 11) {
		disc(0, 0, 8.0 - $y * 0.13, 6.6 - $y * 0.09, $y, $y, $robe);
	}
	painting(sub {
		# Hem: dark copper under a copper line.
		box(-9, 0, -9, 8, 0, 8, $dcopper);
		box(-9, 1, -9, 8, 1, 8, $copper);
		# Leather apron down the front, stitched edges.
		box(-4, 2, -9, 3, 11, -2, $leather);
		box(-4, 2, -9, -4, 11, -2, $dleather);
		box(3, 2, -9, 3, 11, -2, $dleather);
		# Belt.
		box(-9, 10, -9, 8, 11, 8, $dleather);
	});
	cutting(sub {
		for my $x (-8 .. 7) {
			for my $z (-7 .. 6) {
				next unless ragged($x, 0, $z, 3) < 0.18;
				box($x, 0, $z, $x, 0, $z, 'x');
			}
		}
	});
	# Buckle, a key ring, a little purse on the belt.
	box(-1, 10, -7, 0, 11, -7, $gold);
	box(5, 7, -5, 5, 9, -5, $iron);
	box(5, 6, -6, 6, 6, -6, $brass);
	box(-7, 7, -2, -5, 10, 1, $leather);
	box(-6, 10, -3, -6, 10, -3, $gold);

	# ------------------------------------------------------------ Torso
	part('Torso', 'Body', [ -0.5, 12, -0.5 ]);
	for my $y (12 .. 19) {
		disc(0, 0, 6.0 - ($y - 12) * 0.12, 4.8, $y, $y, $robe);
	}
	painting(sub {
		# Cream shirt in a V, copper-edged.
		for my $y (13 .. 19) {
			my $w = int(($y - 12) / 2);
			box(-1 - $w, $y, -9, $w, $y, -1, $cream);
			box(-2 - $w, $y, -9, -2 - $w, $y, -1, $copper);
			box(1 + $w, $y, -9, 1 + $w, $y, -1, $copper);
		}
		# The pack's straps over the shoulders.
		box(-5, 12, -9, -4, 19, -1, $dleather);
		box(3, 12, -9, 4, 19, -1, $dleather);
	});
	# Rust scarf round the neck, its tail hanging down the front.
	for my $y (18 .. 20) {
		disc(-0.5, 0, 5.2 - ($y - 18) * 0.5, 4.0, $y, $y, $scarf);
	}
	box(1, 14, -6, 2, 18, -6, $scarf);
	box(1, 13, -6, 2, 13, -6, tex('red_cloth', 0.45));

	# ------------------------------------------------------------ Head: hood
	part('Head', 'Torso', [ -0.5, 20, -0.5 ]);
	# Just the spectacles: a little Neon, like the merchant's eyes.
	neon('Head');
	ell(-0.5, 24.5, 0, 4.7, 4.6, 4.8, $robe);
	cutting(sub { box(-3, 20, -7, 2, 27, -2, 'x') });
	# The face, half in the hood's shadow.
	box(-3, 20, -2, 2, 27, -1, $dark);
	box(-3, 22, -2, 2, 26, -2, $skin);
	box(-1, 23, -3, 0, 24, -3, tex('skin', 0.85));
	# A big grey beard and moustache.
	box(-3, 19, -3, 2, 22, -3, $beard);
	box(-2, 18, -4, 1, 21, -4, $beard);
	box(-1, 17, -4, 0, 17, -4, $beard);
	box(-4, 22, -3, 3, 22, -3, $beard);
	# Spectacles: amber lenses on a brass bridge.
	box(-3, 25, -3, -2, 25, -3, $amber);
	box(1, 25, -3, 2, 25, -3, $amber);
	box(-1, 25, -3, 0, 25, -3, $brass);
	# Brim, trimmed in copper.
	box(-4, 28, -6, 3, 28, -4, $robe);
	box(-4, 28, -6, 3, 28, -6, $copper);
	box(-4, 20, -5, -4, 27, -4, $robe);
	box(3, 20, -5, 3, 27, -4, $robe);
	# A copper coin pinned to the brow.
	box(-1, 29, -5, 0, 30, -5, $gold);
	# Short hood tip, drooping back, with a brass bell.
	cap([ -0.5, 28, 1 ], [ -0.5, 30, 4 ], 2.4, 1.5, $robe);
	cap([ -0.5, 30, 4 ], [ -0.5, 28, 7 ], 1.5, 0.9, $robe);
	box(-1, 26, 7, 0, 27, 8, $brass);

	# ------------------------------------------------------------ Right arm + scale
	part('RightArm', 'Torso', [ 5.5, 18.5, -0.5 ]);
	cap([ 5.5, 18, -0.5 ], [ 8, 13, -4.5 ], 2.1, 3.0, $robe);
	cap([ 8, 12.8, -4.6 ], [ 8.2, 12.4, -5.4 ], 2.6, 2.6, $dcopper);
	ell(8.2, 12, -6.5, 1.5, 1.4, 1.5, $skin);

	part('Scale', 'RightArm', [ 8.5, 12, -7.5 ]);
	cyl('y', 8.5, -7.5, 0.7, 12, 20, $brass);
	box(8, 21, -8, 8, 21, -8, $brass);
	box(5, 20, -8, 11, 20, -8, $brass);
	for my $x (5, 11) {
		box($x, 16, -8, $x, 19, -8, $iron);
		disc($x + 0.5, -7.5, 1.8, 1.8, 15, 15, $brass);
		ring($x + 0.5, -7.5, 1.1, 1.9, 16, 16, $brass);
	}
	# A few coins in one pan, a nugget of ore in the other.
	box(5, 16, -8, 5, 16, -7, $gold);
	box(11, 16, -8, 11, 17, -8, $copper);

	# ------------------------------------------------------------ Left arm + pouch
	part('LeftArm', 'Torso', [ -6.5, 18.5, -0.5 ]);
	chain([ [ -6.5, 18, -0.5 ], [ -8.5, 13.5, -1.5 ], [ -6, 10.5, -6 ] ], [ 2.1, 2.4, 3.0 ], $robe);
	cap([ -6, 10.6, -6.1 ], [ -5.8, 10.4, -6.8 ], 2.6, 2.6, $dcopper);
	ell(-5.5, 10.3, -7.5, 1.5, 1.2, 1.6, $skin);

	part('Pouch', 'LeftArm', [ -5.5, 9, -8.5 ]);
	ell(-5.5, 7.5, -8.5, 2.3, 2.5, 2.3, $leather);
	box(-7, 9, -10, -4, 9, -7, $dleather);
	box(-6, 10, -9, -5, 10, -8, $dleather);
	# Coins peeking out of the neck.
	box(-6, 11, -9, -5, 11, -9, $gold);
	box(-5, 11, -8, -5, 11, -8, $gold);
	box(-6, 5, -11, -5, 6, -11, $gold);

	# ------------------------------------------------------------ Pack
	part('Pack', 'Body', [ -0.5, 12, 7 ]);
	neon('Pack');
	box(-5, 9, 5, 4, 18, 9, tex('leather', 0.9));
	box(-5, 15, 9, 4, 18, 9, $canvas);
	box(-5, 9, 5, 4, 9, 9, $dleather);
	box(-1, 11, 10, 0, 14, 10, $dleather);
	# A rolled blanket on top, a copper pan on one side, a lantern on the other.
	cyl('x', 7, 20, 1.7, -6, 5, $scarf);
	box(-3, 18, 5, -3, 21, 9, $dleather);
	box(2, 18, 5, 2, 21, 9, $dleather);
	box(5, 11, 5, 5, 15, 8, $copper);
	box(5, 16, 6, 5, 17, 7, $dleather);
	box(-7, 10, 6, -6, 10, 8, $iron);
	box(-7, 14, 6, -6, 14, 8, $iron);
	box(-7, 11, 6, -6, 13, 8, $amber);
	glowlight(-1.6, 3.0, 1.75, 8, 'ffb85a');
});
$m->{joints}{Body}{pivot} = [ -0.5, 10, -0.5 ];
1;
