# Shroomling: a walking glowcap from the Glowshroom Grotto. A pale stem
# body with a sleepy face, stubby arms and legs, and a big blue cap
# spotted with glowing dots and frilled with gills underneath.
use strict; use warnings;
use VoxLib;

model('Shroomling', voxel => 0.2, desc => 'Walking glowcap mushroom with a sleepy face, stubby limbs and a glowing spotted cap');

color(stem => 228, 216, 190);
color(stemShade => 190, 176, 150);
color(cap => 62, 112, 222);
color(capDark => 38, 72, 160);
color(spot => 160, 240, 255, glow => 1);
color(gill => 152, 132, 172);
color(eye => 30, 20, 40);
color(cheek => 232, 152, 172);

my $stem = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 71) < 0.2 ? 'stemShade' : 'stem' };
my $cap = sub {
	my ($x, $y, $z) = @_;
	return 'spot' if VoxLib::cellnoise($x, $y, $z, 3, 72) < 0.16 && $y > 18;
	return $y < 18 ? 'capDark' : 'cap';
};

# ---- Body: the stem, with the face.
part('Body', undef, [ 0, 9, 0 ], 'Root: waddle');
cap([ 0, 4, 0 ], [ 0, 15, 0 ], 5.5, 4.6, $stem);
both(sub {
	my $s = shift;
	box($s * 2, 11, -5, $s * 2, 11, -5, 'eye');
	box($s * 3, 10, -4.5, $s * 3, 10, -4.5, 'cheek');
});
box(-1, 9, -5, 1, 9, -5, 'eye');

# ---- Cap: dome, gills underneath, glowing spots.
part('Cap', 'Body', [ 0, 15, 0 ], 'Cap: bob, puff');
masked(sub { $_[1] >= 16 }, sub { ell(0, 18, 0, 10, 6.5, 10, $cap) });
ell(0, 16, 0, 9.2, 1.2, 9.2, 'gill');
cap([ 0, 23, 0 ], [ 0, 25, 1 ], 1.2, 0.5, 'spot');

# ---- Limbs.
mirror(sub {
	part(side('Arm'), 'Body', [ $S * 5, 12, 0 ], 'Shoulder');
	cap([ $S * 5, 12, 0 ], [ $S * 7.5, 8, -1 ], 1.4, 1.2, 'stemShade');
	part(side('Leg'), 'Body', [ $S * 2.5, 5, 0 ], 'Hip');
	cap([ $S * 2.5, 5, 0 ], [ $S * 2.8, 1, -0.5 ], 1.8, 1.8, 'stemShade');
	ell($S * 2.8, 0.6, -1.2, 2, 0.8, 2.4, 'stemShade');
});

finish();
