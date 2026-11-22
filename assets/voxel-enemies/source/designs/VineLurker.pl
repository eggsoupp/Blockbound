# Vine Lurker: a carnivorous plant of the Lush Hollow. A bulb of leaves on
# shuffling roots, a long stalk carrying a flytrap head with thorny teeth
# and a glowing throat, and two thorned vines it lashes with.
use strict; use warnings;
use VoxLib;

model('VineLurker', voxel => 0.2, desc => 'Carnivorous flytrap plant on shuffling roots, with thorned vines and a glowing throat');

color(leaf => 64, 140, 58);
color(leafDark => 38, 96, 40);
color(stalk => 86, 120, 48);
color(root => 96, 70, 44);
color(trap => 176, 40, 60);
color(trapInner => 232, 96, 110);
color(throat => 255, 210, 90, glow => 1);
color(thorn => 236, 226, 180);
color(flower => 255, 130, 200);

my $leaf = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 131) < 0.35 ? 'leafDark' : 'leaf' };

# ---- Roots: the bulb, sitting on splayed roots.
part('Roots', undef, [ 0, 6, 0 ], 'Root: shuffle');
ell(0, 7, 0, 7, 5, 7, $leaf);
for my $a (0, 60, 120, 180, 240, 300) {
	my $r = $a * 3.14159 / 180;
	chain([ [ sin($r) * 4, 4, cos($r) * 4 ], [ sin($r) * 8, 1.5, cos($r) * 8 ], [ sin($r) * 10, 0, cos($r) * 10 ] ], [ 1.4, 1.1, 0.7 ], 'root');
}
for my $a (30, 150, 270) {
	my $r = $a * 3.14159 / 180;
	ell(sin($r) * 5, 11, cos($r) * 5, 1.2, 1.2, 1.2, 'flower');
}

# ---- Stalk, then the trap head (upper lobe) and its jaw (lower lobe).
part('Stalk', 'Roots', [ 0, 10, 0 ], 'Stalk: sway, strike');
chain([ [ 0, 10, 0 ], [ 0, 18, -1 ], [ 0, 24, -3 ] ], [ 2, 1.7, 1.5 ], 'stalk');

part('Head', 'Stalk', [ 0, 25, -3 ], 'Trap: upper lobe');
masked(sub { $_[1] >= 25 }, sub { ell(0, 25, -9, 5, 4, 6.5, 'trap') });
masked(sub { $_[1] == 25 }, sub { painting(sub { ell(0, 25, -9, 4.4, 4, 6, 'trapInner') }) });
for my $i (-4 .. 4) {
	my $z = -9 + $i * 1.4;
	my $x = sqrt(abs(25 - ($i * 1.4) ** 2 * 25 / 42)) ;
	cap([ $x, 25, $z ], [ $x + 0.5, 23, $z ], 0.4, 0.2, 'thorn');
	cap([ -$x, 25, $z ], [ -$x - 0.5, 23, $z ], 0.4, 0.2, 'thorn');
}

part('Jaw', 'Stalk', [ 0, 25, -3 ], 'Trap: lower lobe');
masked(sub { $_[1] < 25 }, sub { ell(0, 25, -9, 5, 3.4, 6.5, 'trap') });
ell(0, 24, -9, 2.4, 1, 3, 'throat');

# ---- Vines: two thorned whips from the bulb.
mirror(sub {
	part(side('Vine'), 'Roots', [ $S * 5, 9, -2 ], 'Vine lash');
	chain([ [ $S * 5, 9, -2 ], [ $S * 9, 13, -4 ], [ $S * 12, 10, -7 ], [ $S * 13, 6, -9 ] ], [ 1.1, 0.9, 0.7, 0.5 ], 'stalk');
	cap([ $S * (8 + $_ * 2), 12 - $_, -4 - $_ ], [ $S * (8.5 + $_ * 2), 13.5 - $_, -4.5 - $_ ], 0.4, 0.2, 'thorn') for (0, 1, 2);
	ell($S * 13, 6, -9, 1.2, 1.2, 1.2, 'leafDark');
});

finish();
