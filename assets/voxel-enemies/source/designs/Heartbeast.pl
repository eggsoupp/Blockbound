# Heartbeast: a hulking flesh golem the Crimson grew around a heart. Raw
# meat bound with pale tissue, bone spurs on a hunched back, huge fists,
# and a burning heart beating behind a cage of ribs in its open chest.
use strict; use warnings;
use VoxLib;

model('Heartbeast', voxel => 0.2, desc => 'Hulking Crimson flesh golem with a burning heart beating in its open ribcage');

color(meat => 152, 40, 48);
color(meatDark => 98, 22, 32);
color(tissue => 216, 152, 134);
color(bone => 228, 216, 190);
color(boneDark => 170, 154, 126);
color(heart => 255, 44, 64, glow => 1);
color(heartCore => 255, 190, 176, glow => 1);
color(vein => 255, 86, 90, glow => 1);
color(eye => 255, 230, 120, glow => 1);
color(cavity => 40, 6, 12);

my $meat = sub {
	my ($x, $y, $z) = @_;
	return 'vein' if VoxLib::noise($x, $y, $z, 21) < 0.02;
	my $n = VoxLib::cellnoise($x, $y, $z, 3, 9);
	return $n < 0.18 ? 'tissue' : $n < 0.45 ? 'meatDark' : 'meat';
};

# ---- Body: belly, barrel chest, hunched back; an open ribcage in front.
part('Body', undef, [ 0, 30, 0 ], 'Root body: stomp sway');
ell(0, 30, 0, 11, 9, 8, $meat);
ell(0, 45, -1, 14, 11, 10, $meat);
ell(0, 51, 6, 12, 9, 9, $meat);
cutting(sub { ell(0, 45, -11, 7, 8, 5) });
ell(0, 45, -6, 6.5, 7.5, 2, 'cavity');
for my $y (39, 42, 45, 48, 51) {
	box(-7, $y, -10, 7, $y, -9, 'bone');
}
box(-1, 38, -11, 1, 53, -10, 'boneDark');	# sternum
for my $p ([ -7, 0 ], [ -2, 3 ], [ 3, 1 ], [ 8, -1 ], [ -10, -3 ], [ 11, -4 ]) {
	my ($x, $dz) = @$p;
	cap([ $x, 55, 6 + $dz ], [ $x * 1.2, 63 - abs($x) / 3, 10 + $dz ], 1.8, 0.4, sub { $_[1] > 58 ? 'bone' : 'boneDark' });
}

# ---- Heart: its own part, so it can throb.
part('Heart', 'Body', [ 0, 45, -8 ], 'Heart: throb');
ell(0, 45, -8, 4.2, 4.8, 3.4, 'heart');
ell(0, 45, -10.5, 2, 2.4, 1.2, 'heartCore');
cap([ 0, 49, -8 ], [ 2, 53, -6 ], 1.3, 0.8, 'heart');
cap([ -1, 49, -8 ], [ -3, 52, -5 ], 1.1, 0.7, 'heart');

# ---- Head: small, sunk between the shoulders; bone jaw and tusks.
part('Head', 'Body', [ 0, 55, -10 ], 'Neck');
ell(0, 57, -13, 4.6, 4.2, 4.6, $meat);
cap([ 0, 55, -13 ], [ 0, 53, -17 ], 3.6, 3, 'bone');
both(sub {
	my $s = shift;
	ell($s * 2, 58.5, -16.5, 0.9, 0.9, 0.9, 'eye');
	cap([ $s * 2.5, 54, -16 ], [ $s * 4, 58, -18 ], 0.9, 0.3, 'bone');
});

# ---- Arms: enormous, knuckles near the ground.
mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 14, 52, -2 ], 'Shoulder');
	ell($S * 14, 53, -2, 6, 5.5, 6, $meat);
	cap([ $S * 14, 52, -2 ], [ $S * 17, 38, -4 ], 5.2, 4.4, $meat);
	cap([ $S * 16, 57, -1 ], [ $S * 19, 61, 1 ], 1.4, 0.4, 'bone');

	part(side('Forearm'), side('UpperArm'), [ $S * 17, 38, -4 ], 'Elbow');
	cap([ $S * 17, 38, -4 ], [ $S * 17, 21, -6 ], 4.6, 5, $meat);
	ell($S * 17, 16, -6, 6, 5.5, 6, 'meatDark');
	box($S * 14, $_, -12, $S * 20, $_ + 1, -11, 'bone') for (14, 17);
});

# ---- Legs: short and thick.
mirror(sub {
	part(side('Thigh'), 'Body', [ $S * 7, 26, 2 ], 'Hip');
	cap([ $S * 7, 26, 2 ], [ $S * 8, 14, 0 ], 5, 4.2, $meat);
	part(side('Shin'), side('Thigh'), [ $S * 8, 14, 0 ], 'Knee');
	cap([ $S * 8, 14, 0 ], [ $S * 8, 3, 1 ], 4, 4.5, 'meatDark');
	box($S * 4, 0, -5, $S * 12, 2, 5, 'meatDark');
	cap([ $S * (5 + $_ * 3), 1, -5 ], [ $S * (5 + $_ * 3), 0.5, -7 ], 0.8, 0.4, 'bone') for (0, 1, 2);
});

finish();
