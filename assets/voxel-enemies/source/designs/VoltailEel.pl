# Voltail Eel: a long storm eel that crawls out of the lakes when it rains.
# Dark teal hide with glowing yellow dashes down its flanks, a finned
# crest, a wide fanged mouth and a tail fin that crackles. The front of
# its body rears up off the ground like a cobra's.
use strict; use warnings;
use VoxLib;

model('VoltailEel', voxel => 0.2, desc => 'Storm eel with glowing yellow flank stripes, a finned crest and a crackling tail fin');

color(hide => 32, 74, 84);
color(hideDark => 18, 42, 52);
color(belly => 204, 194, 142);
color(stripe => 255, 232, 70, glow => 1);
color(fin => 64, 146, 156);
color(finGlow => 130, 255, 240, glow => 1);
color(eye => 255, 255, 190, glow => 1);
color(mouth => 44, 10, 22);
color(tooth => 240, 236, 220);

my $hide = sub {
	my ($x, $y, $z, $base) = @_;
	return 'belly' if $y < 3.5;
	return 'stripe' if abs($x) >= 3 && ($z + 64) % 8 < 3 && $y > 4;
	return VoxLib::cellnoise($x, $y, $z, 2, 51) < 0.3 ? 'hideDark' : 'hide';
};
# A dorsal fin along a run of points (thin plate in the x = 0 plane).
sub crest {
	my ($pts, $h) = @_;
	for my $i (0 .. $#$pts - 1) {
		my ($a, $b) = ($pts->[$i], $pts->[ $i + 1 ]);
		prism('x', [ [ $a->[2], $a->[1] ], [ $b->[2], $b->[1] ], [ $b->[2], $b->[1] + $h ], [ $a->[2] + 2, $a->[1] + $h + 1 ] ], 0, 0,
			sub { $_[1] > ($a->[1] + $b->[1]) / 2 + $h - 1.5 ? 'finGlow' : 'fin' });
	}
}

# ---- Body: the middle of the eel, on the ground.
part('Body', undef, [ 0, 6, 6 ], 'Root: slither');
chain([ [ 0, 7, -4 ], [ 0, 5.5, 6 ], [ 0, 5, 18 ] ], [ 5, 5, 4.6 ], $hide);
crest([ [ 0, 11, -3 ], [ 0, 10, 6 ], [ 0, 9.5, 17 ] ], 2.5);

# ---- Neck: rearing up.
part('Neck', 'Body', [ 0, 8, -4 ], 'Neck: rear, strike');
chain([ [ 0, 8, -4 ], [ 0, 16, -10 ], [ 0, 24, -12 ] ], [ 4.6, 4.2, 3.8 ], $hide);
crest([ [ 0, 12, 0 ], [ 0, 20, -5 ], [ 0, 27, -8 ] ], 2.5);

# ---- Head: wide, flat, fanged; barbels that glow.
part('Head', 'Neck', [ 0, 24, -12 ], 'Head: strike');
ell(0, 26, -17, 5, 3.4, 7, $hide);
both(sub {
	my $s = shift;
	ell($s * 3.4, 27.5, -19, 1, 1, 1, 'eye');
	chain([ [ $s * 3, 24.5, -22 ], [ $s * 6, 23, -23 ], [ $s * 8, 21, -21 ] ], [ 0.6, 0.5, 0.4 ], 'finGlow');
	cap([ $s * 2.2, 24.5, -22 ], [ $s * 2.2, 23, -22.5 ], 0.5, 0.3, 'tooth');
});
crest([ [ 0, 29, -20 ], [ 0, 29.5, -15 ], [ 0, 28, -11 ] ], 2);

part('Jaw', 'Head', [ 0, 24, -13 ], 'Jaw: bite');
ell(0, 23, -18, 4.4, 1.6, 6, 'belly');
box(-3, 24, -23, 3, 24, -14, 'mouth');
cap([ $_, 24, -21 ], [ $_, 25.5, -21.5 ], 0.5, 0.3, 'tooth') for (-2, 2);

# ---- Tail, in three parts for the slither wave.
part('Seg2', 'Body', [ 0, 5, 18 ], 'Body: wave');
chain([ [ 0, 5, 18 ], [ 0, 4.6, 30 ] ], [ 4.6, 4 ], $hide);
crest([ [ 0, 9.5, 18 ], [ 0, 8.5, 30 ] ], 2.2);
part('Seg3', 'Seg2', [ 0, 4.6, 30 ], 'Body: wave');
chain([ [ 0, 4.6, 30 ], [ 0, 4.2, 42 ] ], [ 4, 3 ], $hide);
crest([ [ 0, 8.5, 30 ], [ 0, 7, 42 ] ], 2);
part('Tail', 'Seg3', [ 0, 4.2, 42 ], 'Tail: wave, crackle');
chain([ [ 0, 4.2, 42 ], [ 0, 4, 52 ] ], [ 3, 1 ], $hide);
prism('x', [ [ 48, 4 ], [ 58, 11 ], [ 60, 4 ], [ 58, 1 ] ], 0, 0, sub { $_[2] > 55 ? 'finGlow' : 'fin' });

finish();
