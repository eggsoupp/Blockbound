# Pill Bug: a cave woodlouse the size of a dog. Banded grey armour plates
# over many little legs, two feelers and a pale underside; it curls into a
# ball and rolls at you.
use strict; use warnings;
use VoxLib;

model('PillBug', voxel => 0.2, desc => 'Dog-sized cave woodlouse with banded grey plates that curls into a ball and rolls');

color(plate => 120, 126, 136);
color(plateDark => 84, 88, 98);
color(plateLight => 160, 166, 176);
color(belly => 200, 190, 170);
color(leg => 70, 64, 60);
color(eye => 16, 16, 20);

my $plate = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 2;
	my $b = int($z + 40) % 3;
	return $b == 0 ? 'plateDark' : $y > 6 && abs($x) < 1.5 ? 'plateLight' : 'plate';
};

part('Body', undef, [ 0, 4, 0 ], 'Root: crawl, roll');
ell(0, 3.6, 0, 4.4, 4, 4, $plate);
part('Front', 'Body', [ 0, 3, -3 ], 'Front: curl');
ell(0, 3.2, -4.6, 4, 3.6, 3, $plate);
ell(0, 2.6, -7, 2.6, 2.2, 1.6, 'plateDark');
both(sub {
	my $s = shift;
	rbox($s * 1.6, 3.2, -8.4, $s * 1.6, 3.2, -8.4, 'eye');
	chain([ [ $s * 1, 3.4, -8.4 ], [ $s * 2.6, 5, -10.4 ], [ $s * 4, 4.4, -11.4 ] ], 0.4, 'leg');
});
part('Back', 'Body', [ 0, 3, 3 ], 'Back: curl');
ell(0, 3.2, 4.6, 4, 3.6, 3, $plate);
ell(0, 2.4, 7, 2.6, 2, 1.6, 'plateDark');

mirror(sub {
	for my $k (0 .. 2) {
		my $z = -3 + $k * 3;
		part(side("Leg$k"), 'Body', [ $S * 2.8, 1.6, $z ], "Legs $k");
		cap([ $S * 2.8, 1.6, $z ], [ $S * 4.2, 0.5, $z - 0.4 ], 0.5, 0.4, 'leg');
		cap([ $S * 2.8, 1.6, $z + 1.4 ], [ $S * 4.2, 0.5, $z + 1 ], 0.5, 0.4, 'leg');
	}
});

finish();
