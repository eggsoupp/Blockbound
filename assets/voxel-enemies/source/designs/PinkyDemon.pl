# Pinky Demon: the Crimson's brute, rebuilt as one anatomy. Its body IS its
# head: a great hunched mass with a brow over small burning eyes, two horns
# sweeping forward, a ridge of bony plates down the back, and a maw across the
# whole front whose lower jaw is its own part. Huge arms walk on their
# knuckles; short legs on clawed feet push from behind. Cracked pink-red hide.
# Joint names match the old pack rig (Creatures.PinkyDemon and its clips).
use strict; use warnings;
use VoxLib;

my $U = 2;
model('PinkyDemon', voxel => 0.1, unit => $U, desc => 'Hulking pink-red demon whose body is a fanged maw, with horns, a plated back and knuckle-walking arms');

color(skin => 214, 100, 94);
color(skinDark => 162, 60, 58);
color(crack => 120, 36, 40);
color(belly => 236, 150, 132);
color(horn => 228, 216, 192);
color(hornDark => 150, 132, 112);
color(eye => 255, 214, 70, glow => 1);
color(maw => 92, 22, 30);
color(tongue => 196, 70, 90);
color(tooth => 240, 232, 210);
color(claw => 60, 44, 44);
color(plate => 150, 70, 64);

my $hide = sub {
	my ($x, $y, $z) = @_;
	my ($fx, $fy, $fz) = map { $_ / $U } ($x, $y, $z);
	# Cracks: thin lines where a warped grid meets.
	my $w = VoxLib::noise(int($fx / 3), int($fy / 3), int($fz / 3), 581) * 2;
	my $gx = ($fx + $fy * 0.35 + $w) / 4.2;
	my $gz = ($fz - $fy * 0.3 + $w) / 4.6;
	return 'crack' if abs($gx - int($gx + 0.5)) < 0.07 || abs($gz - int($gz + 0.5)) < 0.07;
	return 'skinDark' if VoxLib::cellnoise($x, $y, $z, 4, 582) < 0.16;
	return 'skin';
};

# ---- Hips: the haunches.
part('Hips', undef, [ 0, 18, 4 ], 'Root: lumber');
ell(0, 19, 4.6, 9, 5.6, 7, $hide);

mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 6, 17, 5 ], 'Hip');
	cap([ $S * 6, 17, 5 ], [ $S * 7.4, 9.6, 3.6 ], 4.2, 3.6, $hide);
	part(side('Shin'), side('Thigh'), [ $S * 7.4, 9.6, 3.6 ], 'Knee');
	cap([ $S * 7.4, 9.6, 3.6 ], [ $S * 7.4, 3, 4.6 ], 3.4, 3.0, $hide);
	ell($S * 7.4, 1.8, 3, 3.6, 1.9, 4.6, 'skinDark');
	for my $t (-1, 0, 1) { cap([ $S * 7.4 + $t * 2, 1.2, -0.6 ], [ $S * 7.4 + $t * 2.4, 0.6, -3 ], 0.9, 0.4, 'claw') }
});

# ---- Body: the great hunched head-body, the belly, the plated back.
part('Body', 'Hips', [ 0, 22, 3 ], 'Spine: heave');
ell(0, 31, -0.6, 13, 12.4, 11.4, $hide);
ell(0, 25.4, -3.6, 9.4, 6.6, 7.6, 'belly');						# underside
for my $k (0 .. 5) {
	my $y = 41 - $k * 2.6;
	my $z = 4 + $k * 1.6;
	masked(sub { abs($_[0]) / $U <= 1.2 }, sub {
		cap([ 0, $y, $z ], [ 0, $y + 2.6 - $k * 0.2, $z + 2.4 ], 2.0 - $k * 0.15, 0.6, 'plate');
	});
}
# The face: a brow ridge, small burning eyes, the upper lip and teeth.
both(sub { my $s = shift; cap([ $s * 0.8, 36.6, -11.6 ], [ $s * 8.2, 39.2, -9.6 ], 1.6, 2.2, 'skinDark') });	# an angry V of a brow
both(sub {
	my $s = shift;
	ell($s * 4.2, 35.6, -11.2, 1.5, 1.1, 0.9, 'crack');
	ell($s * 4.2, 35.6, -11.6, 1.1, 0.8, 0.7, 'eye');
	ell($s * 1.4, 33.6, -12.4, 0.6, 0.5, 0.5, 'crack');				# nostrils
});
cutting(sub { ell(0, 28.6, -10, 9.4, 2.6, 4.8) });					# the mouth opening
ell(0, 28.8, -6.8, 8.6, 2.2, 3.6, 'maw');						# the throat
for my $t (-4 .. 4) {
	my $x = $t * 2.0;
	cap([ $x, 30.6, -11.6 + abs($t) * 0.42 ], [ $x, 28.6 - (abs($t) % 2) * 0.6, -11.8 + abs($t) * 0.45 ], 0.8, 0.25, 'tooth');
}
# Horns from the brow, sweeping out, then forward and up.
both(sub {
	my $s = shift;
	chain([ [ $s * 8, 39.6, -6 ], [ $s * 12, 43, -7 ], [ $s * 13.4, 46.4, -10.4 ], [ $s * 12.6, 48.8, -13.6 ] ], [ 2.2, 1.7, 1.1, 0.4 ],
		sub { $_[1] / $U > 46 ? 'hornDark' : 'horn' });
});

# ---- Jaw: the lower jaw across the whole front, fangs up.
part('Jaw', 'Body', [ 0, 28, -5 ], 'Jaw: roar');
ell(0, 25.8, -7.6, 9.4, 3.0, 4.8, $hide);
painting(sub { ell(0, 27.2, -8, 8.2, 1.4, 4.0, 'tongue') });
both(sub {
	my $s = shift;
	cap([ $s * 6.2, 27, -11 ], [ $s * 6.6, 31, -11.6 ], 1.1, 0.35, 'tooth');		# fangs
	cap([ $s * 3.2, 27, -11.6 ], [ $s * 3.2, 29, -11.8 ], 0.7, 0.25, 'tooth');
});

# ---- Arms: from the sides of the body, down to fists that walk on the knuckles.
mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 11.6, 33, -1 ], 'Shoulder');
	cap([ $S * 11.6, 33, -1 ], [ $S * 15.4, 21.4, -3.4 ], 4.6, 3.8, $hide);
	part(side('Forearm'), side('UpperArm'), [ $S * 15.4, 21.4, -3.4 ], 'Elbow');
	cap([ $S * 15.4, 21.4, -3.4 ], [ $S * 15.8, 8.6, -4.6 ], 3.8, 4.4, $hide);
	ell($S * 15.8, 5.4, -5, 4.6, 4.6, 4.8, 'skinDark');					# fist
	for my $t (-1, 0, 1) { cap([ $S * 15.8 + $t * 2.4, 2.4, -8.6 ], [ $S * 15.8 + $t * 2.6, 0.8, -9.8 ], 1.0, 0.4, 'claw') }
});

finish();
