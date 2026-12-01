# Sand Wyrm: a giant worm that only surfaces in a sandstorm. A ringed body
# of sandy armour plates rising out of the ground, and a round maw that
# opens in three toothed petals around a dark throat.
use strict; use warnings;
use VoxLib;

model('SandWyrm', voxel => 0.2, desc => 'Giant ringed sand worm rising from the ground, with a three-petal toothed maw');

color(plate => 202, 168, 112);
color(plateDark => 150, 118, 74);
color(skin => 170, 120, 96);
color(throat => 60, 20, 24);
color(tooth => 246, 240, 220);
color(gem => 255, 200, 90, glow => 1);

my $rings = sub {
	my ($x, $y, $z) = @_;
	return 'skin' if $z > 3;
	return ($y % 4 == 0) ? 'plateDark' : 'plate';
};

# ---- Base: the part of the body still in the ground, a collar of sand.
part('Base', undef, [ 0, 4, 0 ], 'Root: surface, sway');
cyl('y', 0, 0, 7.5, 0, 8, $rings);
ell(0, 0.5, 0, 11, 1.2, 11, 'plateDark');

# ---- Body, in two rising segments that curve forward.
part('Seg1', 'Base', [ 0, 8, 0 ], 'Body: sway');
chain([ [ 0, 8, 0 ], [ 0, 16, -1 ], [ 0, 22, -3 ] ], [ 7, 6.6, 6.2 ], $rings);
part('Seg2', 'Seg1', [ 0, 22, -3 ], 'Neck: rear, strike');
chain([ [ 0, 22, -3 ], [ 0, 28, -6 ], [ 0, 32, -10 ] ], [ 6.2, 5.8, 5.6 ], $rings);
both(sub { my $s = shift; ell($s * 5, 27, -5, 0.8, 0.8, 0.8, 'gem') });

# ---- Maw: three petals round the throat (one part each, so they open).
part('Head', 'Seg2', [ 0, 32, -10 ], 'Head');
cyl('z', 0, 33, 5.6, -14, -10, 'plate', inner => 3);
ell(0, 33, -12, 3.4, 3.4, 2, 'throat');
for my $i (1 .. 3) {
	my $a = ($i - 1) * 120 + 90;
	my $r = $a * 3.14159 / 180;
	my ($cx, $cy) = (cos($r) * 4, 33 + sin($r) * 4);
	part("Petal$i", 'Head', [ $cx, $cy, -14 ], 'Maw petal');
	prism('z', [ [ $cx - sin($r) * 3.5, $cy + cos($r) * 3.5 ], [ $cx + sin($r) * 3.5, $cy - cos($r) * 3.5 ], [ $cx + cos($r) * 4, $cy + sin($r) * 4 ] ], -16, -14, 'plateDark');
	for my $t (-1, 0, 1) {
		my @p = ($cx - sin($r) * $t * 2, $cy + cos($r) * $t * 2);
		cap([ $p[0], $p[1], -15 ], [ $p[0] - cos($r) * 2, $p[1] - sin($r) * 2, -17 ], 0.6, 0.2, 'tooth');
	}
}

finish();
