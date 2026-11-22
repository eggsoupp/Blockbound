# Mosquito: a swamp mosquito as big as a crow. A thin striped body, a
# swollen red belly, long dangling legs, glassy wings and a needle
# proboscis. Lakes, at night.
use strict; use warnings;
use VoxLib;

model('Mosquito', voxel => 0.2, desc => 'Crow-sized swamp mosquito with a blood-swollen belly, dangling legs and a needle proboscis');

color(body => 70, 66, 60);
color(stripe => 210, 210, 200);
color(blood => 190, 30, 40);
color(bloodGlow => 255, 70, 70, glow => 1);
color(wing => 200, 220, 230);
color(eye => 150, 30, 30);
color(needle => 40, 36, 34);

part('Body', undef, [ 0, 16, 0 ], 'Root: hover');
ell(0, 16, -1, 1.8, 1.8, 2.2, 'body');
part('Abdomen', 'Body', [ 0, 16, 1 ], 'Abdomen: drink');
cap([ 0, 16, 1 ], [ 0, 14, 9 ], 1.6, 2.6, sub { $_[2] > 4 ? ($_[1] < 14 ? 'bloodGlow' : 'blood') : (int($_[2] + 20) % 2 ? 'stripe' : 'body') });

part('Head', 'Body', [ 0, 16, -3 ], 'Head: stab');
ell(0, 16, -4, 1.4, 1.4, 1.2, 'body');
both(sub { my $s = shift; rbox($s * 1, 16.5, -4.8, $s * 1, 16.5, -4.8, 'eye') });
cap([ 0, 15.5, -5 ], [ 0, 13, -11 ], 0.5, 0.3, 'needle');

mirror(sub {
	part(side('Wing'), 'Body', [ $S * 1.2, 17.5, -0.5 ], 'Wing: whine');
	prism('y', [ [ $S * 1.2, -1 ], [ $S * 9, 2 ], [ $S * 9, 4 ], [ $S * 1.2, 1 ] ], 18, 18, 'wing');
	for my $k (0 .. 2) {
		part(side("Leg$k"), 'Body', [ $S * 1, 14.5, -1.4 + $k * 1.2 ], "Leg $k");
		chain([ [ $S * 1, 14.5, -1.4 + $k * 1.2 ], [ $S * 5, 15, -3 + $k * 3 ], [ $S * 6, 6, -4 + $k * 4 ] ], [ 0.45, 0.4, 0.3 ], sub { int($_[1] + 30) % 3 ? 'body' : 'stripe' });
	}
});

finish();
