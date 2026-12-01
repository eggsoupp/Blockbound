# Frostfang Wolf: a pale Tundra wolf that hunts in packs at night. Grey
# and white fur, an icy blue mane of frozen spikes along the neck and
# shoulders, glowing eyes and icicle fangs.
use strict; use warnings;
use VoxLib;

model('FrostfangWolf', voxel => 0.2, desc => 'Pale pack wolf with an icy blue mane of frozen spikes, glowing eyes and icicle fangs');

color(fur => 214, 220, 230);
color(furShade => 160, 168, 184);
color(furDark => 104, 112, 130);
color(ice => 150, 214, 255);
color(iceGlow => 200, 246, 255, glow => 1);
color(eye => 120, 230, 255, glow => 1);
color(nose => 30, 30, 36);

my $fur = sub {
	my ($x, $y, $z) = @_;
	return 'furDark' if $y > 23 && $z > -8;
	my $n = VoxLib::cellnoise($x, $y, $z, 2, 211);
	return $n < 0.25 ? 'furShade' : 'fur';
};

part('Body', undef, [ 0, 19, 0 ], 'Root body: lope, pounce');
ell(0, 20, -6, 6, 6.4, 9, $fur);
ell(0, 19, 7, 5.2, 5.2, 9, $fur);
for my $p ([ -2, 26, -11 ], [ 2, 26, -10 ], [ 0, 27, -7 ], [ -3, 25, -4 ], [ 3, 25, -5 ]) {
	cap($p, [ $p->[0] * 1.4, $p->[1] + 4, $p->[2] + 2 ], 1.1, 0.3, sub { $_[1] > $p->[1] + 2 ? 'iceGlow' : 'ice' });
}

part('Head', 'Body', [ 0, 22, -13 ], 'Neck: bite, howl');
cap([ 0, 21, -13 ], [ 0, 23, -18 ], 4, 3.6, $fur);
ell(0, 23.5, -19.5, 4, 3.6, 4, $fur);
cap([ 0, 22.5, -21 ], [ 0, 21.5, -27 ], 2.6, 1.8, $fur);
box(0, 22, -27.5, 0, 22, -27.5, 'nose');
both(sub {
	my $s = shift;
	ell($s * 2.2, 24.5, -22, 0.8, 0.6, 0.6, 'eye');
	cap([ $s * 2.4, 26, -17 ], [ $s * 3, 30, -16.5 ], 1.2, 0.3, $fur);
	cap([ $s * 1.4, 21, -25 ], [ $s * 1.4, 19, -25.5 ], 0.5, 0.2, 'iceGlow');	# fangs
});

part('Jaw', 'Head', [ 0, 21, -19 ], 'Jaw');
cap([ 0, 20.2, -20 ], [ 0, 20, -26 ], 2.2, 1.6, 'furShade');

mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 4.5, 17, -9 ], 'Front leg: shoulder');
	cap([ $S * 4.5, 18, -9 ], [ $S * 5, 9, -10 ], 2.4, 1.7, $fur);
	part(side('Forepaw'), side('Foreleg'), [ $S * 5, 9, -10 ], 'Front leg: elbow');
	cap([ $S * 5, 9, -10 ], [ $S * 5, 1.5, -11 ], 1.6, 1.5, $fur);
	ell($S * 5, 1, -12, 2, 1.1, 2.4, 'furShade');

	part(side('Hindleg'), 'Body', [ $S * 4.5, 18, 10 ], 'Hind leg: hip');
	ell($S * 4.5, 16, 11, 2.6, 4.4, 3.6, $fur);
	cap([ $S * 4.5, 17, 11 ], [ $S * 5, 9, 14 ], 2.2, 1.6, $fur);
	part(side('Hindpaw'), side('Hindleg'), [ $S * 5, 9, 14 ], 'Hind leg: hock');
	cap([ $S * 5, 9, 14 ], [ $S * 5, 1.5, 12 ], 1.5, 1.4, $fur);
	ell($S * 5, 1, 11, 1.9, 1.1, 2.3, 'furShade');
});

part('Tail', 'Body', [ 0, 21, 16 ], 'Tail');
chain([ [ 0, 21, 16 ], [ 0, 20, 22 ], [ 0, 16, 26 ] ], [ 2, 2.4, 1.2 ], $fur);
ell(0, 15.5, 26.5, 1.2, 1.4, 1.2, 'iceGlow');

finish();
