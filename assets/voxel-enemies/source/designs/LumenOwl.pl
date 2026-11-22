# Lumen Owl: a glowing owl of the Hallow night. White plumage traced with
# gold, enormous amber eyes, ear tufts, broad two-part wings that it keeps
# beating to hover, and gold talons. It never lands (lowest voxel well up).
use strict; use warnings;
use VoxLib;

model('LumenOwl', voxel => 0.2, desc => 'Hovering glowing white owl with gold markings, enormous amber eyes and broad wings');

color(plume => 246, 244, 236);
color(plumeShade => 210, 204, 220);
color(gold => 232, 196, 92);
color(goldGlow => 255, 226, 140, glow => 1);
color(eye => 255, 190, 60, glow => 1);
color(pupil => 30, 20, 20);
color(beak => 220, 170, 80);
color(talon => 70, 56, 40);

my $plume = sub {
	my ($x, $y, $z) = @_;
	return 'goldGlow' if VoxLib::noise($x, $y, $z, 231) < 0.035;
	return (($y + 40) % 4 == 0 && $z > -3) ? 'plumeShade' : 'plume';
};

part('Body', undef, [ 0, 22, 0 ], 'Root: hover');
ell(0, 21, 0, 5.5, 7, 5, $plume);
masked(sub { $_[2] < -3 }, sub { painting(sub { ell(0, 20, 0, 6, 6, 6, 'plumeShade') }) });

part('Head', 'Body', [ 0, 27, -0.5 ], 'Head: swivel');
ell(0, 30, -0.5, 5, 4.4, 4.6, $plume);
both(sub {
	my $s = shift;
	ell($s * 2.1, 30.5, -4.5, 1.6, 1.6, 0.6, 'eye');
	box($s * 2.1, 30.5, -5.2, $s * 2.1, 30.5, -5.2, 'pupil');
	cap([ $s * 3, 33.5, -1 ], [ $s * 4.2, 37, 0 ], 1.1, 0.3, 'gold');	# ear tufts
});
cap([ 0, 29.5, -5 ], [ 0, 28, -6 ], 0.8, 0.3, 'beak');

mirror(sub {
	part(side('Wing'), 'Body', [ $S * 5, 25, 0.5 ], 'Wing: beat');
	prism('z', [ [ $S * 5, 26 ], [ $S * 12, 28 ], [ $S * 16, 24 ], [ $S * 12, 19 ], [ $S * 5, 18 ] ], 0, 1.5, $plume);
	part(side('WingTip'), side('Wing'), [ $S * 15, 25, 0.5 ], 'Wing tip: follow');
	prism('z', [ [ $S * 15, 26 ], [ $S * 21, 25 ], [ $S * 22, 21 ], [ $S * 18, 20 ], [ $S * 15, 22 ] ], 0, 1, sub { $_[0] * $S > 19 ? 'gold' : 'plume' });

	part(side('Talon'), 'Body', [ $S * 2, 15, -0.5 ], 'Legs: grab');
	cap([ $S * 2, 15, -0.5 ], [ $S * 2, 11, -1 ], 1, 0.8, 'plumeShade');
	cap([ $S * (2 + $_ * 0.8), 11, -1 ], [ $S * (2 + $_ * 1.2), 9.5, -2.5 ], 0.4, 0.2, 'talon') for (-1, 0, 1);
});

part('Tail', 'Body', [ 0, 17, 3.5 ], 'Tail fan');
prism('x', [ [ 3.5, 17 ], [ 8, 14 ], [ 8, 10 ], [ 4, 12 ] ], -2, 2, $plume);

finish();
