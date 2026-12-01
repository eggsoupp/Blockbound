# Mire Hydra: a three-headed swamp hydra of the lakes. A squat, scaled
# body on four short legs, a finned tail, and three long necks fanning out
# to three heads with yellow eyes and fanged jaws. A rare giant.
use strict; use warnings;
use VoxLib;

model('MireHydra', voxel => 0.2, desc => 'Three-headed swamp hydra with a scaled body, three long necks and a finned tail');

color(scale => 58, 112, 82);
color(scaleDark => 34, 76, 54);
color(belly => 192, 192, 122);
color(fin => 92, 162, 122);
color(eye => 255, 222, 62, glow => 1);
color(mouth => 82, 20, 30);
color(tooth => 240, 236, 220);
color(venom => 150, 255, 92, glow => 1);

my $hide = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 341) < 0.35 ? "scaleDark" : "scale" };
my $scale = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 14;
	return VoxLib::cellnoise($x, $y, $z, 2, 341) < 0.35 ? 'scaleDark' : 'scale';
};

part('Body', undef, [ 0, 20, 0 ], 'Root body: wade');
ell(0, 21, 2, 13, 11, 16, $scale);
for my $z (-8, -2, 4, 10) {
	prism('x', [ [ $z - 2, 30 ], [ $z + 2, 30 ], [ $z, 35 ] ], 0, 0, 'fin');
}

# ---- Three necks fanning out, each with its head.
for my $h ([ 'L', -1 ], [ 'M', 0 ], [ 'R', 1 ]) {
	my ($n, $s) = @$h;
	my $bx = $s * 6;
	my $tx = $s * 14;
	my $ty = $s == 0 ? 54 : 46;
	my $tz = $s == 0 ? -26 : -20;
	part("Neck$n", 'Body', [ $bx, 26, -10 ], "Neck $n");
	chain([ [ $bx, 26, -10 ], [ $s * 9, 36, -16 ], [ $tx, $ty, $tz ] ], [ 4.4, 3.8, 3.4 ], $scale);
	part("Head$n", "Neck$n", [ $tx, $ty, $tz ], "Head $n: bite");
	ell($tx, $ty + 1, $tz - 5, 4, 3.2, 6, $scale);
	ell($tx, $ty - 1.5, $tz - 6, 3.4, 1.4, 5, 'belly');
	rbox($tx - 3, $ty - 0.5, $tz - 10, $tx + 3, $ty - 0.5, $tz - 3, 'mouth');
	cap([ $tx + $_, $ty, $tz - 9 ], [ $tx + $_, $ty - 2, $tz - 9.5 ], 0.5, 0.2, 'tooth') for (-2, 2);
	ell($tx + $_ * 2.6, $ty + 3, $tz - 7, 0.9, 0.9, 0.9, 'eye') for (-1, 1);
	cap([ $tx, $ty + 3, $tz - 2 ], [ $tx, $ty + 7, $tz + 2 ], 1.2, 0.3, 'fin');
}
ell(0, 49, -33, 1, 1, 1, 'venom');	# venom on the middle head's lips

mirror(sub {
	for my $l ([ 'Fore', -9 ], [ 'Hind', 10 ]) {
		my ($n, $z) = @$l;
		part(side($n . 'leg'), 'Body', [ $S * 10, 14, $z ], "$n leg");
		cap([ $S * 10, 14, $z ], [ $S * 12, 2, $z - 1 ], 3.6, 3, $hide);
		ell($S * 12, 1.2, $z - 3, 3.4, 1.2, 4, 'scaleDark');
	}
});

part('Tail', 'Body', [ 0, 20, 17 ], 'Tail');
chain([ [ 0, 20, 17 ], [ 0, 16, 28 ] ], [ 6, 4.4 ], $scale);
part('TailTip', 'Tail', [ 0, 16, 28 ], 'Tail tip: sweep');
chain([ [ 0, 16, 28 ], [ 0, 12, 40 ] ], [ 4.4, 1 ], $scale);
prism('x', [ [ 34, 14 ], [ 44, 20 ], [ 44, 8 ] ], 0, 0, 'fin');

finish();
