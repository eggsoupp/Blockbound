# Geode Golem: a stone golem of the Prismatic Geode, cracked open on the
# chest to a glowing crystal core, grown over with violet crystal clusters
# on its shoulders and back, with crystal knuckles.
use strict; use warnings;
use VoxLib;

model('GeodeGolem', voxel => 0.2, desc => 'Stone golem split open on a glowing crystal core, grown over with violet crystal clusters');

color(rock => 134, 126, 146);
color(rockDark => 96, 90, 108);
color(crystal => 172, 112, 255);
color(crystalGlow => 222, 182, 255, glow => 1);
color(core => 255, 140, 255, glow => 1);
color(eye => 220, 160, 255, glow => 1);

my $rock = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 101) < 0.35 ? 'rockDark' : 'rock' };
sub cluster {
	my ($at, $dirs, $r) = @_;
	for my $d (@$dirs) {
		my @b = map { $at->[$_] + $d->[$_] } 0 .. 2;
		cap($at, \@b, $r, 0.4, sub { $_[1] > $b[1] - 1.5 ? 'crystalGlow' : 'crystal' });
	}
}

# ---- Body: a boulder of a torso, the core showing in the chest.
part('Body', undef, [ 0, 26, 0 ], 'Root body');
ell(0, 30, 0, 10, 11, 8, $rock);
cutting(sub { ell(0, 34, -8, 4, 4, 3) });
ell(0, 34, -6, 3.4, 3.4, 2.4, 'core');
cluster([ 0, 38, 7 ], [ [ 0, 8, 3 ], [ -3, 6, 4 ], [ 3, 7, 4 ] ], 1.8);
cluster([ -4, 32, 8 ], [ [ -2, 5, 3 ], [ 1, 4, 4 ] ], 1.4);

# ---- Head: a squat block, glowing slit eyes.
part('Head', 'Body', [ 0, 41, -2 ], 'Neck');
ell(0, 44, -3, 4.6, 4, 4.2, $rock);
box(-3, 44, -7, -1, 44, -7, 'eye');
box(1, 44, -7, 3, 44, -7, 'eye');
cluster([ 0, 47, -2 ], [ [ 0, 4, 1 ], [ 2, 3, 1 ] ], 1);

# ---- Arms: crystal-studded shoulders, fists with crystal knuckles.
mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 11, 38, 0 ], 'Shoulder');
	ell($S * 11, 39, 0, 5, 4.6, 5, $rock);
	cap([ $S * 11, 38, 0 ], [ $S * 13, 27, -1 ], 4, 3.6, $rock);
	cluster([ $S * 12, 42, 0 ], [ [ $S * 3, 5, 1 ], [ $S * 1, 6, -1 ], [ $S * 4, 3, 2 ] ], 1.5);
	part(side('Forearm'), side('UpperArm'), [ $S * 13, 27, -1 ], 'Elbow');
	cap([ $S * 13, 27, -1 ], [ $S * 13, 16, -3 ], 3.8, 4.4, $rock);
	ell($S * 13, 13, -3.5, 5, 4.6, 5, 'rockDark');
	cluster([ $S * 13, 13, -8 ], [ [ 0, 1, -2 ], [ $S * 2, 2, -2 ], [ -$S * 2, 1, -2 ] ], 0.9);

	part(side('Thigh'), 'Body', [ $S * 5.5, 22, 1 ], 'Hip');
	cap([ $S * 5.5, 22, 1 ], [ $S * 6, 11, 0 ], 4, 3.8, $rock);
	part(side('Shin'), side('Thigh'), [ $S * 6, 11, 0 ], 'Knee');
	cap([ $S * 6, 11, 0 ], [ $S * 6, 3, 0.5 ], 3.6, 4.4, $rock);
	box($S * 2.5, 0, -4, $S * 9.5, 2, 4, 'rockDark');
});

finish();
