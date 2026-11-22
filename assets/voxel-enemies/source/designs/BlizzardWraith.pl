# Blizzard Wraith: a spirit that only walks in a Tundra blizzard. A hooded
# cloak of packed snow over nothing, two cold eyes in the dark of the hood,
# a crown of ice, long sleeves ending in icicle claws, and no legs: the
# cloak streams away into snow. It hovers (lowest voxel well off the floor).
use strict; use warnings;
use VoxLib;

model('BlizzardWraith', voxel => 0.2, desc => 'Hovering snow-cloaked spirit of the blizzard with an ice crown and icicle claws');

color(cloak => 226, 238, 252);
color(cloakShade => 176, 200, 232);
color(cloakDeep => 118, 148, 196);
color(ice => 156, 218, 255);
color(iceGlow => 196, 246, 255, glow => 1);
color(eye => 110, 240, 255, glow => 1);
color(void => 18, 26, 46);

my $cloak = sub {
	my ($x, $y, $z) = @_;
	my $n = VoxLib::cellnoise($x, $y, $z, 2, 17);
	return $n < 0.08 ? 'cloakDeep' : $n < 0.35 ? 'cloakShade' : 'cloak';
};

# ---- Cloak: shoulders and the robe down to the waist.
part('Cloak', undef, [ 0, 30, 0 ], 'Root: hover, drift');
cap([ 0, 40, 0 ], [ 0, 22, 1 ], 5.5, 8.5, $cloak);
ell(0, 38, 0, 8, 3.4, 5.5, $cloak);
cutting(sub { ell(0, 30, 1, 4.5, 9, 6) });	# hollow inside
ell(0, 30, 0, 4.2, 8, 5.2, 'void');

# ---- Head: the hood, a dark face, eyes, a crown of ice.
part('Head', 'Cloak', [ 0, 41, 0 ], 'Neck');
ell(0, 45, 0, 5.4, 6, 5.4, $cloak);
cap([ 0, 49, 1 ], [ 0, 53, 4 ], 2, 0.4, $cloak);
cutting(sub { ell(0, 44, -4, 3.4, 4, 2.6) });
ell(0, 44, -2.4, 3.3, 4, 1.6, 'void');
both(sub { my $s = shift; ell($s * 1.4, 45, -3.6, 0.8, 0.6, 0.6, 'eye') });
for my $a (-60, -30, 0, 30, 60) {
	my $r = $a * 3.14159 / 180;
	my ($x, $z) = (sin($r) * 4.6, -cos($r) * 4.2 + 0.5);
	cap([ $x, 49, $z ], [ $x * 1.3, 55 - abs($a) / 30, $z * 1.2 - 1 ], 1, 0.3, sub { $_[1] > 52 ? 'iceGlow' : 'ice' });
}

# ---- Wisp: the cloak's tail, streaming back into snow, in two parts.
part('WispUpper', 'Cloak', [ 0, 21, 1 ], 'Tail: drift');
chain([ [ 0, 21, 1 ], [ 0, 15, 3 ], [ 0, 11, 5 ] ], [ 8, 6, 4.5 ], $cloak);
cutting(sub {
	for my $a (0 .. 17) {
		my $r = $a * 20 * 3.14159 / 180;
		my $n = 2 + int(VoxLib::noise($a, 3, 3, 4) * 4);
		box(sin($r) * 6, 11, cos($r) * 6 + 3, sin($r) * 7, 11 + $n, cos($r) * 7 + 3);
	}
});
part('WispLower', 'WispUpper', [ 0, 11, 5 ], 'Tail tip: trail');
chain([ [ 0, 11, 5 ], [ 0, 7, 8 ], [ 0, 5, 11 ] ], [ 4.4, 2.6, 1 ], $cloak);
ell(0, 5, 11, 1, 1, 1, 'iceGlow');

# ---- Arms: long sleeves, icicle claws.
mirror(sub {
	part(side('UpperArm'), 'Cloak', [ $S * 6, 38, 0 ], 'Shoulder');
	cap([ $S * 6, 38, 0 ], [ $S * 9, 30, -2 ], 2, 2.6, $cloak);
	part(side('Forearm'), side('UpperArm'), [ $S * 9, 30, -2 ], 'Elbow: claws');
	cap([ $S * 9, 30, -2 ], [ $S * 11, 23, -5 ], 2.6, 3.2, $cloak);
	ell($S * 11, 22.5, -5.5, 1.5, 1.5, 1.5, 'void');
	for my $f (-1, 0, 1) {
		cap([ $S * (11 + $f), 22, -6 ], [ $S * (11 + $f * 1.5), 16, -9 ], 0.8, 0.3, sub { $_[1] < 18 ? 'iceGlow' : 'ice' });
	}
});

finish();
