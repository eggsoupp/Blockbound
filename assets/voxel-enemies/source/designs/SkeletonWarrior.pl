# Skeleton Warrior: a skeleton (SkeletonKit) in a dented iron helm with a
# nose guard and a ragged red tabard, a notched sword in the right hand and
# a round wooden shield with an iron rim and boss on the left forearm.
use strict; use warnings;
use VoxLib;
use SkeletonKit;

my $U = 2;
model('SkeletonWarrior', voxel => 0.1, unit => $U, desc => 'Skeleton warrior in a dented helm and red tabard with a notched sword and a round shield');

color(bone => 230, 222, 198);
color(boneDark => 184, 174, 150);
color(socket => 24, 20, 24);
color(eye => 255, 120, 80, glow => 1);
color(iron => 146, 148, 154);
color(ironDark => 100, 102, 110);
color(rust => 140, 86, 54);
color(cloth => 150, 44, 40);
color(clothDark => 108, 30, 28);
color(wood => 128, 90, 54);
color(woodDark => 96, 66, 38);
color(leather => 110, 76, 46);

SkeletonKit::body();
my $iron = sub { my $n = VoxLib::cellnoise(@_[0 .. 2], 2, 571); $n < 0.12 ? 'rust' : $n < 0.35 ? 'ironDark' : 'iron' };

# ---- The helm: an iron dome down to the brow, a nose guard, a dent.
use_part('Head');
masked(sub { $_[1] / $U > 35.8 }, sub { ell(0, 35.8, -0.2, 3.3, 3.4, 3.4, $iron) });
cyl('y', 0, -0.2, 3.35, 35.8, 36.4, 'ironDark');
cap([ 0, 36.2, -3.4 ], [ 0, 34.2, -3.6 ], 0.4, 0.35, 'iron');
cutting(sub { ell(1.8, 38.6, -2.6, 0.7, 0.7, 0.7) });

# ---- A ragged red tabard hanging from the belt, front and back.
use_part('Torso');
for my $side (-1, 1) {
	masked(sub { $side * $_[2] > 0 }, sub {
		box(-2.4, 15.6, $side * 2.3 - 0.3, 2.4, 22.8, $side * 2.3 + 0.3, sub { VoxLib::cellnoise(@_[0 .. 2], 2, 572) < 0.3 ? 'clothDark' : 'cloth' });
	});
}
cutting(sub { for my $k (-2 .. 2) { box($k * 1.1 - 0.25, 15.4, -4, $k * 1.1 + 0.25, 15.6 + ($k % 2) * 1.2 + 0.6, 4) } });
cyl('y', 0, 0.6, 2.9, 22.2, 22.9, 'leather');

# ---- The sword in the right hand, point forward.
part('Sword', 'RightForearm', [ 5.1, 16.6, -0.8 ], 'Sword grip');
cap([ 5.1, 16.6, 0.8 ], [ 5.1, 16.6, -1.6 ], 0.45, 0.45, 'leather');
cap([ 3.8, 16.6, -1.8 ], [ 6.4, 16.6, -1.8 ], 0.45, 0.45, 'ironDark');	# guard
masked(sub { abs($_[0] / $U - 5.1) <= 0.35 }, sub {
	prism('x', [ [ -2, 17.4 ], [ -10.6, 17.2 ], [ -11.8, 16.6 ], [ -10.6, 16 ], [ -2, 15.8 ] ], 4.6, 5.6, $iron);
});
cutting(sub { box(4.6, 15.8, -7.2, 5.6, 16.1, -6.6) });

# ---- The shield on the left forearm, facing out.
part('Shield', 'LeftForearm', [ -5.0, 19.6, -0.4 ], 'Shield strap');
cyl('x', 0, 19.6, 3.8, -6.6, -5.9, sub { my ($r) = sqrt(($_[2] / $U + 0.4) ** 2 + ($_[1] / $U - 19.6) ** 2); $r > 3.2 ? 'ironDark' : (int($_[2] / $U + 10) % 2 ? 'wood' : 'woodDark') });
ell(-6.8, 19.6, -0.4, 0.5, 1.0, 1.0, 'iron');
cutting(sub { ell(-6.6, 21.6, -2.4, 0.6, 0.6, 0.6) });

finish();
