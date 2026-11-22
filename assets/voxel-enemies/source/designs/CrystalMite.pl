# Crystal Mite: a tiny geode mite with a cluster of prismatic crystals
# growing from its back, a stony body and six spindly legs. Comes in
# swarms; the crystals shatter into shards.
use strict; use warnings;
use VoxLib;

model('CrystalMite', voxel => 0.2, desc => 'Tiny geode mite with a cluster of prismatic crystals on its back and six spindly legs');

color(stone => 96, 88, 110);
color(stoneDark => 66, 60, 80);
color(cryA => 210, 120, 255, glow => 1);
color(cryB => 110, 220, 255, glow => 1);
color(cryC => 255, 160, 220, glow => 1);
color(leg => 60, 54, 70);
color(eye => 255, 255, 255, glow => 1);

part('Body', undef, [ 0, 3, 0 ], 'Root: skitter');
ell(0, 3, 0, 3, 2.2, 3.4, sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 471) < 0.35 ? 'stoneDark' : 'stone' });
ell(0, 2.8, -3.4, 1.8, 1.4, 1.4, 'stoneDark');
both(sub { my $s = shift; rbox($s * 0.8, 3.2, -4.8, $s * 0.8, 3.2, -4.8, 'eye') });
part('Crystals', 'Body', [ 0, 4.6, 0 ], 'Crystals: flare');
my @c = ([ 0, 0, 0, 7, 'cryA' ], [ 1.8, 0.4, -1, 4.6, 'cryB' ], [ -1.6, -0.4, 1, 5, 'cryC' ], [ 0.8, -1, 1.8, 4, 'cryA' ], [ -1.2, 1, -1.6, 3.4, 'cryB' ]);
for my $k (@c) {
	my ($x, $tx, $z, $h, $col) = @$k;
	cap([ $x, 4.6, $z ], [ $x + $tx + $x * 0.4, 4.6 + $h, $z + $z * 0.3 ], 1.1, 0.4, $col);
}

mirror(sub {
	for my $k (0 .. 2) {
		my $z = -2 + $k * 2;
		part(side("Leg$k"), 'Body', [ $S * 2.2, 2.6, $z ], "Leg $k");
		chain([ [ $S * 2.2, 2.6, $z ], [ $S * 4.4, 4, $z + ($k - 1) ], [ $S * 5.4, 0.5, $z + ($k - 1) * 1.8 ] ], [ 0.45, 0.4, 0.3 ], 'leg');
	}
});

finish();
