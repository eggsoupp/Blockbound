# Magma Salamander: a long lava lizard of the Magma Depths. Basalt-dark
# scales split by glowing cracks, a frilled head, a sprawled four-legged
# stance and a long tail ending in a molten tip.
use strict; use warnings;
use VoxLib;

model('MagmaSalamander', voxel => 0.2, desc => 'Basalt-scaled lava lizard with glowing cracks, a fiery frill and a molten tail tip');

color(basalt => 56, 48, 52);
color(basaltDark => 34, 28, 32);
color(crack => 255, 122, 30, glow => 1);
color(crackHot => 255, 212, 92, glow => 1);
color(frill => 186, 62, 30);
color(belly => 122, 62, 42);
color(eye => 255, 240, 120, glow => 1);
color(tooth => 236, 222, 196);

my $hide = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 5;
	my $n = VoxLib::noise($x, $y, $z, 81);
	return 'crackHot' if $n < 0.03;
	return 'crack' if $n < 0.11 || ($z + 60) % 6 == 0 && $y > 9;
	return VoxLib::cellnoise($x, $y, $z, 2, 82) < 0.3 ? 'basaltDark' : 'basalt';
};

# ---- Body: low and long.
part('Body', undef, [ 0, 8, 0 ], 'Root: sprawl wave');
chain([ [ 0, 8, -13 ], [ 0, 8, 0 ], [ 0, 7.5, 12 ] ], [ 5, 5.6, 4.6 ], $hide);
for my $z (-10, -5, 0, 5, 10) {
	cap([ 0, 12, $z ], [ 0, 14.5, $z + 1 ], 1.2, 0.4, 'crack');	# dorsal spines
}

# ---- Head: wide, frilled, glowing eyes.
part('Head', 'Body', [ 0, 9, -15 ], 'Head: breath');
ell(0, 9.5, -21, 4.6, 3.4, 6, $hide);
for my $a (-70, -35, 0, 35, 70) {
	my $r = $a * 3.14159 / 180;
	cap([ sin($r) * 3, 11, -16 ], [ sin($r) * 8, 11 + cos($r) * 5, -14 ], 1, 0.5, sub { $_[1] > 14 ? 'crack' : 'frill' });
}
both(sub { my $s = shift; ell($s * 3.4, 11, -22, 0.9, 0.9, 0.9, 'eye') });

part('Jaw', 'Head', [ 0, 7.5, -17 ], 'Jaw: open');
ell(0, 6.8, -22, 4, 1.5, 5.5, 'belly');
cap([ $_, 8, -26 ], [ $_, 9, -26 ], 0.4, 0.3, 'tooth') for (-2, 2);

# ---- Tail, in two parts.
part('Tail', 'Body', [ 0, 7.5, 14 ], 'Tail: sway');
chain([ [ 0, 7.5, 14 ], [ 0, 7, 25 ] ], [ 4.2, 3.2 ], $hide);
part('TailTip', 'Tail', [ 0, 7, 25 ], 'Tail tip: lash');
chain([ [ 0, 7, 25 ], [ 0, 6, 37 ] ], [ 3.2, 0.8 ], $hide);
ell(0, 6, 36, 1.4, 1.4, 1.6, 'crackHot');

# ---- Legs: sprawled out to the sides, two segments each.
mirror(sub {
	for my $l ([ 'Fore', -9 ], [ 'Hind', 9 ]) {
		my ($n, $z) = @$l;
		part(side($n . 'leg'), 'Body', [ $S * 4.5, 7, $z ], "$n leg");
		cap([ $S * 4.5, 7, $z ], [ $S * 9, 5, $z - 1 ], 1.9, 1.6, $hide);
		part(side($n . 'foot'), side($n . 'leg'), [ $S * 9, 5, $z - 1 ], "$n foot");
		cap([ $S * 9, 5, $z - 1 ], [ $S * 9.5, 1, $z - 2 ], 1.5, 1.4, $hide);
		cap([ $S * (9.5 + $_), 0.5, $z - 3 ], [ $S * (9.5 + $_ * 1.4), 0, $z - 5 ], 0.5, 0.3, 'tooth') for (-1, 0, 1);
	}
});

finish();
