# Ancient Treant: an old oak that walks. A grooved bark trunk with a face
# in the hollows (glowing green eyes, a knot of a mouth), a huge leafy crown
# with blossoms, branch arms ending in twig fingers, and two root legs
# whose roots splay over the ground. A rare giant of the Plains.
use strict; use warnings;
use VoxLib;

model('AncientTreant', voxel => 0.2, desc => 'Walking ancient oak with a bark face, a blossoming leaf crown, branch arms and root legs');

color(bark => 96, 70, 46);
color(barkDark => 62, 44, 30);
color(barkLight => 134, 100, 66);
color(leaf => 72, 142, 58);
color(leafDark => 46, 102, 42);
color(leafLight => 112, 182, 72);
color(moss => 92, 132, 52);
color(eye => 180, 255, 120, glow => 1);
color(sap => 255, 190, 70, glow => 1);
color(flower => 255, 202, 222);
color(hollow => 30, 20, 14);

my $bark = sub {
	my ($x, $y, $z) = @_;
	return 'moss' if VoxLib::cellnoise($x, $y, $z, 3, 301) < 0.1;
	return 'barkDark' if (int(atan2($z, $x) * 6) + 40) % 3 == 0;
	return VoxLib::cellnoise($x, $y, $z, 2, 302) < 0.25 ? 'barkLight' : 'bark';
};
my $leaves = sub {
	my ($x, $y, $z) = @_;
	return 'flower' if VoxLib::noise($x, $y, $z, 303) < 0.025;
	my $n = VoxLib::cellnoise($x, $y, $z, 3, 304);
	return $n < 0.3 ? 'leafDark' : $n < 0.6 ? 'leaf' : 'leafLight';
};

# ---- Trunk: the body, with the face in it.
part('Trunk', undef, [ 0, 40, 0 ], 'Root: lumber');
cap([ 0, 28, 0 ], [ 0, 72, 0 ], 12, 10, $bark);
cutting(sub {
	both(sub { my $s = shift; ell($s * 4, 62, -10, 2.4, 2, 2) });
	ell(0, 54, -10, 3.4, 1.6, 2);
});
both(sub { my $s = shift; ell($s * 4, 62, -9, 1.4, 1.2, 1, 'eye') });
ell(0, 54, -9, 2.8, 1.2, 1, 'hollow');
ell(-5, 44, -10, 1, 2, 0.6, 'sap');

# ---- Crown: the canopy (its own part, so it sways), ragged at the edge.
part('Crown', 'Trunk', [ 0, 72, 0 ], 'Crown: sway');
ell(0, 86, 0, 22, 15, 18, $leaves);
cutting(sub {
	for my $a (0 .. 35) {
		my $r = $a * 10 * 3.14159 / 180;
		my $n = VoxLib::noise($a, 2, 2, 305);
		ell(sin($r) * 22, 80 + $n * 10, cos($r) * 18, 3 + $n * 3, 3, 3) if $n < 0.5;
	}
});
for my $c ([ 16, 92, 4 ], [ -15, 90, -6 ], [ 4, 98, 10 ], [ -6, 96, -12 ], [ 18, 80, -8 ], [ -18, 82, 8 ]) {
	ell(@$c, 7, 6, 7, $leaves);
}
for my $b ([ 8, 78, 6 ], [ -9, 80, -4 ], [ 3, 84, -12 ], [ -4, 82, 10 ]) {
	cap([ 0, 72, 0 ], $b, 3, 1.4, 'bark');
}

# ---- Arms: branches, twig fingers, leaf tufts.
mirror(sub {
	part(side('UpperArm'), 'Trunk', [ $S * 11, 64, 0 ], 'Shoulder');
	cap([ $S * 11, 64, 0 ], [ $S * 22, 48, -3 ], 5, 4, $bark);
	ell($S * 18, 58, 0, 4, 3, 4, $leaves);
	part(side('Forearm'), side('UpperArm'), [ $S * 22, 48, -3 ], 'Elbow');
	cap([ $S * 22, 48, -3 ], [ $S * 24, 30, -6 ], 4, 3, $bark);
	for my $f (-1, 0, 1) {
		chain([ [ $S * 24, 30, -6 ], [ $S * (24 + $f * 3), 24, -8 + $f ], [ $S * (24 + $f * 4), 20, -10 + $f ] ], [ 1.4, 1, 0.6 ], 'barkDark');
	}
	ell($S * 25, 34, -4, 3, 3, 3, $leaves);

	part(side('Thigh'), 'Trunk', [ $S * 6, 32, 0 ], 'Hip');
	cap([ $S * 6, 32, 0 ], [ $S * 8, 16, 0 ], 6, 5, $bark);
	part(side('Shin'), side('Thigh'), [ $S * 8, 16, 0 ], 'Knee');
	cap([ $S * 8, 16, 0 ], [ $S * 8, 4, 0 ], 5, 6, $bark);
	for my $a (-60, 0, 60, 180) {
		my $r = $a * 3.14159 / 180;
		chain([ [ $S * 8, 4, 0 ], [ $S * 8 + sin($r) * 6, 1.5, -cos($r) * 6 ], [ $S * 8 + sin($r) * 10, 0, -cos($r) * 10 ] ], [ 2.4, 1.6, 0.8 ], 'barkDark');
	}
});

finish();
