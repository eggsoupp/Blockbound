# Glow Moth: a fluffy cave moth of the Glowshroom Grotto with big feathery
# antennae and broad wings marked with glowing cyan eye-spots that shed
# luminous dust.
use strict; use warnings;
use VoxLib;

model('GlowMoth', voxel => 0.2, desc => 'Fluffy grotto moth with feathery antennae and broad wings marked with glowing eye-spots');

color(fuzz => 220, 214, 236);
color(fuzzDark => 168, 156, 196);
color(wing => 120, 104, 168);
color(wingDark => 76, 64, 120);
color(spot => 90, 240, 255, glow => 1);
color(spotRim => 230, 250, 255, glow => 1);
color(eye => 40, 30, 70);

my $fuzz = sub { VoxLib::noise($_[0], $_[1], $_[2], 451) < 0.3 ? 'fuzzDark' : 'fuzz' };

part('Body', undef, [ 0, 14, 0 ], 'Root: flutter');
ell(0, 14, -0.5, 2.2, 2.2, 2.6, $fuzz);
cap([ 0, 13.6, 1.5 ], [ 0, 12.6, 6.5 ], 1.8, 1.1, sub { int($_[2] + 40) % 2 ? 'fuzz' : 'fuzzDark' });
part('Head', 'Body', [ 0, 14, -3 ], 'Head');
ell(0, 14.4, -3.8, 1.8, 1.8, 1.4, $fuzz);
both(sub {
	my $s = shift;
	ell($s * 1.2, 14.6, -4.8, 0.7, 0.8, 0.6, 'eye');
	chain([ [ $s * 0.6, 15.8, -4.4 ], [ $s * 2, 18.6, -6.4 ], [ $s * 3.6, 19.4, -7.4 ] ], [ 0.4, 0.4, 0.3 ], 'fuzzDark');
	for my $k (1 .. 4) { rbox($s * (1 + $k * 0.6), 17 + $k * 0.6, -5.4 - $k * 0.5, $s * (1.6 + $k * 0.6), 17 + $k * 0.6, -5.4 - $k * 0.5, 'fuzzDark') }
});

mirror(sub {
	my $wing = sub {
		my ($x, $y, $z) = @_;
		my $dx = $x * $S - 7;
		my $dz = $z + 1;
		my $d = sqrt($dx * $dx + $dz * $dz);
		return $d < 1.4 ? 'spot' : $d < 2.4 ? 'spotRim' : $x * $S > 11 ? 'wingDark' : 'wing';
	};
	part(side('Wing'), 'Body', [ $S * 1.6, 15, -1 ], 'Wing: beat');
	prism('y', [ [ $S * 1.6, -3 ], [ $S * 9, -6 ], [ $S * 13, -3 ], [ $S * 12, 2 ], [ $S * 1.6, 1 ] ], 15, 15, $wing);
	part(side('Hindwing'), side('Wing'), [ $S * 1.6, 15, 1 ], 'Hind wing');
	prism('y', [ [ $S * 1.6, 1 ], [ $S * 9, 3 ], [ $S * 9, 8 ], [ $S * 3, 6 ] ], 15, 15, sub { my $d = sqrt(($_[0] * $S - 6.5)**2 + ($_[2] - 5)**2); $d < 1 ? 'spot' : 'wing' });
});

finish();
