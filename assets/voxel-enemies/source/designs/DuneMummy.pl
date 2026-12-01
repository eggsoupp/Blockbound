# Dune Mummy: a desert dead thing that walks at night. Yellowed bandages
# wound round a gaunt body, loose ends trailing, a gold-and-lapis collar,
# and two green coals for eyes in the wrapped face.
use strict; use warnings;
use VoxLib;

model('DuneMummy', voxel => 0.2, desc => 'Bandaged desert mummy with trailing wraps, a gold-and-lapis collar and green coal eyes');

color(wrap => 214, 196, 150);
color(wrapDark => 166, 146, 104);
color(skin => 92, 74, 56);
color(gold => 226, 180, 70);
color(lapis => 46, 80, 170);
color(eye => 120, 255, 140, glow => 1);

my $wrap = sub {
	my ($x, $y, $z) = @_;
	return 'skin' if VoxLib::noise($x, $y, $z, 191) < 0.04;
	return (($y + int($x / 2) + 40) % 3 == 0) ? 'wrapDark' : 'wrap';
};

part('Hips', undef, [ 0, 19, 0 ], 'Root: shamble');
ell(0, 19, 0, 4.4, 3, 3.2, $wrap);
mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 2.5, 18, 0 ], 'Hip');
	cap([ $S * 2.5, 18, 0 ], [ $S * 2.8, 9.5, -1 ], 1.8, 1.5, $wrap);
	part(side('Shin'), side('Thigh'), [ $S * 2.8, 9.5, -1 ], 'Knee');
	cap([ $S * 2.8, 9.5, -1 ], [ $S * 2.8, 1.5, 0.5 ], 1.5, 1.4, $wrap);
	box($S * 1.5, 0, -2, $S * 4, 1, 1.5, 'wrapDark');
});

part('Torso', 'Hips', [ 0, 21, 0 ], 'Waist: stoop');
cap([ 0, 21, 0 ], [ 0, 31, -1 ], 3.8, 4.8, $wrap);
cyl('y', 0, -1, 5.4, 30, 31, sub { (int(atan2($_[2] + 1, $_[0]) * 4) % 2) ? 'lapis' : 'gold' });
chain([ [ 3, 25, 3 ], [ 5, 21, 6 ], [ 4, 16, 8 ] ], [ 0.6, 0.5, 0.4 ], 'wrapDark');	# a loose end

part('Head', 'Torso', [ 0, 33, -1 ], 'Neck: loll');
ell(0, 36, -1.5, 3.4, 3.8, 3.4, $wrap);
both(sub { my $s = shift; ell($s * 1.3, 36.5, -4.6, 0.6, 0.5, 0.4, 'eye') });
chain([ [ -2, 38, 1.5 ], [ -3.5, 35, 4 ], [ -3, 31, 6 ] ], [ 0.5, 0.4, 0.3 ], 'wrapDark');

mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 5, 30, -1 ], 'Shoulder');
	cap([ $S * 5, 30, -1 ], [ $S * 6, 23, -2 ], 1.5, 1.3, $wrap);
	part(side('Forearm'), side('UpperArm'), [ $S * 6, 23, -2 ], 'Elbow');
	cap([ $S * 6, 23, -2 ], [ $S * 6, 16, -4 ], 1.3, 1.1, $wrap);
	ell($S * 6, 15, -4.5, 1.2, 1.4, 1.2, 'skin');
	chain([ [ $S * 6, 18, -3 ], [ $S * 7.5, 14, -1 ], [ $S * 8, 10, 0 ] ], [ 0.4, 0.4, 0.3 ], 'wrapDark');	# trailing wraps
});

finish();
