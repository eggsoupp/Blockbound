# Woolly Tusker: a young Tundra mammoth in a heavy shaggy coat, a domed
# head, a trunk, long curved tusks and pillar legs. It grazes in herds and
# only fights back.
use strict; use warnings;
use VoxLib;

model('WoollyTusker', voxel => 0.2, desc => 'Young shaggy mammoth with a domed head, a trunk and long curved tusks');

color(wool => 120, 82, 56);
color(woolDark => 84, 56, 38);
color(woolLight => 156, 116, 80);
color(skin => 70, 56, 50);
color(tusk => 240, 232, 212);
color(eye => 20, 16, 14);
color(snow => 236, 244, 252);

my $wool = sub {
	my ($x, $y, $z) = @_;
	return 'snow' if $y > 33 && VoxLib::noise($x, $y, $z, 221) < 0.3;
	my $n = VoxLib::cellnoise($x, $y, $z, 2, 222);
	return $n < 0.25 ? 'woolDark' : $n < 0.45 ? 'woolLight' : 'wool';
};

part('Body', undef, [ 0, 22, 0 ], 'Root body: plod');
ell(0, 24, 0, 10, 11, 14, $wool);
ell(0, 30, -6, 9, 8, 8, $wool);	# shoulder hump
for my $x (-9, -6, -3, 0, 3, 6, 9) {
	cap([ $x, 16, -8 ], [ $x * 1.05, 10, -9 ], 1.2, 0.6, $wool);	# shaggy fringe
	cap([ $x, 16, 8 ], [ $x * 1.05, 11, 9 ], 1.1, 0.6, $wool);
}

part('Head', 'Body', [ 0, 27, -13 ], 'Head: toss, gore');
ell(0, 30, -17, 6.4, 7, 6, $wool);
both(sub {
	my $s = shift;
	box($s * 4, 29, -22, $s * 4, 29, -22, 'eye');
	ell($s * 6, 30, -14, 1.6, 3.4, 3, 'woolDark');	# ears
	chain([ [ $s * 3, 23, -21 ], [ $s * 5, 18, -26 ], [ $s * 4, 17, -32 ], [ $s * 1.5, 20, -35 ] ], [ 1.2, 1, 0.8, 0.5 ], 'tusk');
});

part('Trunk', 'Head', [ 0, 25, -22 ], 'Trunk: sway, trumpet');
chain([ [ 0, 25, -22 ], [ 0, 19, -24 ], [ 0, 12, -24 ], [ 0, 8, -22 ] ], [ 2.4, 2, 1.6, 1.3 ], 'skin');

mirror(sub {
	for my $l ([ 'Fore', -8 ], [ 'Hind', 9 ]) {
		my ($n, $z) = @$l;
		part(side($n . 'leg'), 'Body', [ $S * 6, 16, $z ], "$n leg");
		cap([ $S * 6, 16, $z ], [ $S * 6.5, 2, $z ], 3.4, 3.2, $wool);
		cyl('y', $S * 6.5, $z, 3.2, 0, 1.5, 'skin');
	}
});

part('Tail', 'Body', [ 0, 24, 14 ], 'Tail');
chain([ [ 0, 24, 14 ], [ 0, 20, 16 ], [ 0, 17, 16 ] ], [ 0.8, 0.6, 1 ], 'woolDark');

finish();
