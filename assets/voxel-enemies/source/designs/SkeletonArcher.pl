# Skeleton Archer: a skeleton (SkeletonKit) that walks the Plains at night
# with a recurve bow in its left hand and a quiver of fletched arrows on its
# back, a ragged dark hood over its skull.
use strict; use warnings;
use VoxLib;
use SkeletonKit;

my $U = 2;
model('SkeletonArcher', voxel => 0.1, unit => $U, desc => 'Skeleton archer in a ragged hood with a recurve bow and a quiver');

color(bone => 230, 222, 198);
color(boneDark => 184, 174, 150);
color(socket => 24, 20, 24);
color(eye => 150, 220, 255, glow => 1);
color(hood => 62, 58, 66);
color(hoodDark => 44, 40, 48);
color(wood => 112, 78, 46);
color(woodDark => 82, 56, 32);
color(string => 220, 214, 196);
color(leather => 120, 82, 50);
color(feather => 196, 64, 52);

SkeletonKit::body();

# ---- A ragged hood over the skull, its edge hanging in tatters.
use_part('Head');
masked(sub { my ($x, $y, $z) = @_; $y / $U > 37.4 || $z / $U > -1.0 }, sub {
	ell(0, 35.8, 0.2, 3.5, 3.6, 3.6, sub { VoxLib::cellnoise(@_[0 .. 2], 2, 561) < 0.3 ? 'hoodDark' : 'hood' });
});
for my $k (-2 .. 2) { cap([ $k * 1.5, 33.2, 2.6 ], [ $k * 1.7, 31.2 - abs($k) * 0.4, 3.0 ], 0.6, 0.35, 'hoodDark') }

# ---- A quiver on its back, arrows fletched red.
use_part('Torso');
cap([ 1.8, 22.6, 3.4 ], [ -1.4, 30.6, 3.8 ], 1.2, 1.3, 'leather');
cap([ 2.8, 30.4, -0.8 ], [ -3.2, 22.4, 2.8 ], 0.35, 0.35, 'leather');	# strap
for my $a ([ -1.8, 32.6, 3.6 ], [ -0.8, 33, 4.4 ], [ -2.4, 32.2, 4.4 ]) {
	cap([ $a->[0] + 0.6, 30.4, $a->[2] - 0.2 ], $a, 0.25, 0.25, 'wood');
	ell(@$a, 0.45, 0.7, 0.25, 'feather');
}

# ---- The bow in the left hand: a recurve stave, strung.
part('Bow', 'LeftForearm', [ -5.1, 16.6, -0.8 ], 'Bow grip');
chain([ [ -5.1, 9.4, -0.4 ], [ -5.1, 10.6, -1.8 ], [ -5.1, 13.4, -2.6 ], [ -5.1, 16.6, -2.4 ], [ -5.1, 19.8, -2.6 ], [ -5.1, 22.6, -1.8 ], [ -5.1, 23.8, -0.4 ] ],
	[ 0.4, 0.5, 0.55, 0.65, 0.55, 0.5, 0.4 ], 'woodDark');
cap([ -5.1, 15.8, -2.6 ], [ -5.1, 17.4, -2.6 ], 0.75, 0.75, 'leather');	# grip wrap
cap([ -5.1, 9.6, -0.4 ], [ -5.1, 23.6, -0.4 ], 0.25, 0.25, 'string');

finish();
