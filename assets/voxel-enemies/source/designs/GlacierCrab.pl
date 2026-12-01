# Glacier Crab: a crab of the Glacial Rift whose shell is a cap of blue
# glacier ice, with heavy frosted claws, eyes on stalks and six legs.
use strict; use warnings;
use VoxLib;

model('GlacierCrab', voxel => 0.2, desc => 'Crab with a glacier-ice shell, heavy frosted claws and eyes on stalks');

color(ice => 150, 210, 250);
color(iceDeep => 92, 156, 220);
color(iceGlow => 210, 246, 255, glow => 1);
color(body => 70, 92, 130);
color(leg => 96, 120, 160);
color(claw => 196, 230, 255);
color(eye => 20, 24, 40);

my $ice = sub {
	my ($x, $y, $z) = @_;
	return 'iceGlow' if VoxLib::noise($x, $y, $z, 151) < 0.04;
	return VoxLib::cellnoise($x, $y, $z, 3, 152) < 0.4 ? 'iceDeep' : 'ice';
};

part('Body', undef, [ 0, 9, 0 ], 'Root: scuttle sideways');
ell(0, 8, 0, 8, 4, 6.5, 'body');
masked(sub { $_[1] >= 9 }, sub { ell(0, 8, 0.5, 10, 7, 8, $ice) });
for my $p ([ -4, 0 ], [ 4, 1 ], [ 0, 3 ], [ -2, -3 ], [ 3, -2 ]) {
	cap([ $p->[0], 13, $p->[1] ], [ $p->[0] * 1.2, 17, $p->[1] * 1.2 ], 1.3, 0.4, 'iceGlow');
}
both(sub {
	my $s = shift;
	cap([ $s * 2, 10, -6 ], [ $s * 2.4, 14, -7 ], 0.5, 0.5, 'leg');
	ell($s * 2.4, 14.5, -7, 0.9, 0.9, 0.9, 'eye');
});

mirror(sub {
	part(side('Arm'), 'Body', [ $S * 7, 8, -5 ], 'Claw arm');
	chain([ [ $S * 7, 8, -5 ], [ $S * 11, 9, -8 ] ], [ 1.4, 1.3 ], 'leg');
	part(side('Pincer'), side('Arm'), [ $S * 11, 9, -8 ], 'Pincer: snap');
	ell($S * 12, 9, -11, 3, 2.6, 3.4, 'claw');
	cap([ $S * 12.5, 10, -13 ], [ $S * 12, 10.5, -17 ], 1.4, 0.4, 'claw');
	cap([ $S * 11, 8, -13 ], [ $S * 11, 7.5, -16 ], 1.1, 0.3, 'claw');
	for my $k (1 .. 3) {
		my $z = -2 + ($k - 1) * 3.5;
		part(side("Leg$k"), 'Body', [ $S * 7, 7, $z ], "Leg $k");
		chain([ [ $S * 7, 7, $z ], [ $S * 11, 9, $z + 0.5 ], [ $S * 13.5, 0.5, $z + 1 ] ], [ 0.9, 0.8, 0.5 ], 'leg');
	}
});

finish();
