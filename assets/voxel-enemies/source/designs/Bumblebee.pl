# Bumblebee: a fat, fuzzy bumblebee the size of a cat, banded gold and
# black, with clear wings and a small stinger. Day, Plains.
use strict; use warnings;
use VoxLib;

model('Bumblebee', voxel => 0.2, desc => 'Cat-sized fuzzy bumblebee banded gold and black with clear wings');

color(gold => 250, 196, 52);
color(goldFuzz => 255, 222, 110);
color(black => 36, 30, 26);
color(wing => 220, 240, 255);
color(eye => 14, 12, 18);
color(sting => 70, 60, 50);

my $band = sub {
	my ($x, $y, $z) = @_;
	my $b = int(($z + 40) / 2.4) % 2 ? 'black' : 'gold';
	return $b eq 'gold' && VoxLib::noise($x, $y, $z, 411) < 0.2 ? 'goldFuzz' : $b;
};

part('Body', undef, [ 0, 14, 0 ], 'Root: hover');
ell(0, 14, -1, 3.6, 3.4, 3.4, $band);	# thorax
part('Abdomen', 'Body', [ 0, 14, 2 ], 'Abdomen: sting');
ell(0, 13, 5.5, 4.4, 4.2, 5, $band);
cap([ 0, 12, 10 ], [ 0, 11, 12.5 ], 0.6, 0.3, 'sting');

part('Head', 'Body', [ 0, 14, -4 ], 'Head');
ell(0, 14, -5.5, 2.6, 2.4, 2, 'black');
both(sub {
	my $s = shift;
	ell($s * 1.8, 14.6, -6.6, 1, 1.2, 0.8, 'eye');
	chain([ [ $s * 0.8, 16, -6.5 ], [ $s * 1.6, 19, -7.5 ], [ $s * 2.4, 19.6, -9 ] ], 0.5, 'black');
});

mirror(sub {
	part(side('Wing'), 'Body', [ $S * 2, 17, -1 ], 'Wing: buzz');
	prism('y', [ [ $S * 2, -2 ], [ $S * 8, -3 ], [ $S * 10, 1 ], [ $S * 6, 3 ], [ $S * 2, 1 ] ], 18, 18, 'wing');
	for my $k (0 .. 2) {
		part(side("Leg$k"), 'Body', [ $S * 2, 11.5, -2 + $k * 1.6 ], "Leg $k");
		chain([ [ $S * 2, 11.5, -2 + $k * 1.6 ], [ $S * 3.4, 9.5, -2 + $k * 2 ], [ $S * 3, 7.5, -1.5 + $k * 2.2 ] ], 0.5, 'black');
	}
});

finish();
