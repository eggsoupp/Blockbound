# Goblin Bomber: the pack's thrower. The goblin body (GoblinKit) in a red
# bandana with brass goggles pushed up on the brow, a satchel of black
# bombs on its back, and a lit bomb in its fist (its own part).
use strict; use warnings;
use VoxLib;
use GoblinKit;

my $U = 2;
model('GoblinBomber', voxel => 0.1, unit => $U, desc => 'Goblin in a red bandana and brass goggles with a satchel of bombs and a lit bomb in hand');

color(skin => 132, 162, 66);
color(skinDark => 98, 124, 48);
color(skinLight => 166, 192, 96);
color(earIn => 204, 138, 108);
color(eye => 255, 196, 60, glow => 1);
color(pupil => 30, 20, 10);
color(mouth => 50, 24, 22);
color(tooth => 238, 228, 198);
color(leather => 120, 82, 50);
color(leatherDark => 86, 58, 36);
color(strap => 66, 42, 26);
color(buckle => 200, 172, 92);
color(nail => 58, 46, 34);
color(bandana => 178, 50, 40);
color(bandanaDark => 128, 34, 30);
color(brass => 196, 152, 70);
color(lens => 120, 190, 210);
color(bomb => 46, 46, 54);
color(bombLight => 92, 92, 104);
color(fuse => 200, 176, 120);
color(spark => 255, 176, 60, glow => 1);

GoblinKit::body();

# ---- Head gear: a bandana over the crown, knotted behind, and goggles up.
use_part('Head');
painting(sub { ell(0, 24.6, -1.2, 4.2, 1.5, 3.9, sub { (int($_[1] / $U * 2) % 2) ? 'bandana' : 'bandanaDark' }) });
chain([ [ 0, 23.8, 1.4 ], [ 0.6, 22.6, 3.2 ], [ 1.6, 21.6, 4 ] ], [ 0.7, 0.5, 0.35 ], 'bandana');
chain([ [ 0, 23.8, 1.4 ], [ -0.8, 22.8, 3.0 ], [ -1.4, 22.2, 3.8 ] ], [ 0.6, 0.45, 0.3 ], 'bandanaDark');
both(sub {
	my $s = shift;
	ell($s * 1.5, 24.9, -3.9, 1.0, 0.9, 0.55, 'brass');
	ell($s * 1.5, 24.9, -4.25, 0.65, 0.6, 0.35, 'lens');
});
rbox(-0.4, 24.7, -4.1, 0.4, 25.1, -3.8, 'brass');

# ---- A satchel of bombs on its back.
use_part('Torso');
ell(0, 15.4, 3.6, 2.6, 2.3, 1.5, 'leather');
painting(sub { box(-2.6, 16.2, 2, 2.6, 17.8, 5.2, 'leatherDark') });	# flap
for my $b ([ -1.2, 18.0, 3.4 ], [ 0.3, 18.4, 3.9 ], [ 1.5, 17.8, 3.3 ]) {
	ell(@$b, 0.95, 0.95, 0.95, 'bomb');
	cap([ $b->[0], $b->[1] + 0.8, $b->[2] ], [ $b->[0] + 0.3, $b->[1] + 1.5, $b->[2] + 0.2 ], 0.25, 0.2, 'fuse');
}
cap([ -3.4, 18.6, 0.6 ], [ 2.4, 13, 2.6 ], 0.55, 0.55, 'strap');	# satchel strap

# ---- The lit bomb in its right fist.
part('Bomb', 'RightForearm', [ 5.6, 8.4, -1.4 ], 'Bomb in hand');
ell(5.6, 8.1, -2.9, 1.45, 1.45, 1.45, sub { ($_[1] > 8.8 * $U && $_[2] < -3.4 * $U) ? 'bombLight' : 'bomb' });
cyl('y', 5.6, -2.9, 0.55, 9.4, 9.8, 'bombLight');
chain([ [ 5.6, 9.8, -2.9 ], [ 5.7, 10.6, -3.2 ], [ 5.4, 11.2, -3.6 ] ], [ 0.25, 0.25, 0.2 ], 'fuse');
ell(5.4, 11.5, -3.7, 0.45, 0.45, 0.45, 'spark');

finish();
