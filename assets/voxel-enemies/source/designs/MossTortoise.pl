# Moss Tortoise: a huge, slow tortoise of the Lush Hollow, its domed shell
# grown over with moss, little flowers and a glowing mushroom or two.
use strict; use warnings;
use VoxLib;

model('MossTortoise', voxel => 0.2, desc => 'Huge slow tortoise with a mossy domed shell grown over with flowers and glowcaps');

color(shell => 108, 84, 54);
color(shellDark => 74, 56, 36);
color(moss => 74, 150, 62);
color(mossLight => 112, 186, 80);
color(skin => 132, 140, 96);
color(skinDark => 96, 104, 68);
color(flower => 255, 214, 92);
color(glowcap => 140, 230, 255, glow => 1);
color(eye => 24, 22, 20);
color(beak => 206, 196, 150);

my $shell = sub {
	my ($x, $y, $z) = @_;
	if ($y > 18) {
		return 'flower' if VoxLib::noise($x, $y, $z, 141) < 0.02;
		return VoxLib::cellnoise($x, $y, $z, 2, 142) < 0.4 ? 'mossLight' : 'moss';
	}
	return (abs($x) % 5 == 0 || ($z + 50) % 5 == 0) ? 'shellDark' : 'shell';
};
my $skin = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 143) < 0.3 ? 'skinDark' : 'skin' };

# ---- Shell (the body).
part('Shell', undef, [ 0, 14, 0 ], 'Root: shell');
masked(sub { $_[1] >= 9 }, sub { ell(0, 10, 1, 13, 13, 15, $shell) });
ell(0, 9.5, 1, 12, 2.6, 14, 'shellDark');	# plastron rim
cap([ 4, 24, -2 ], [ 4, 26, -2 ], 0.6, 0.6, 'beak');	# a glowcap on the shell
ell(4, 26.5, -2, 1.8, 1, 1.8, 'glowcap');
cap([ -5, 22, 6 ], [ -5, 24, 6 ], 0.5, 0.5, 'beak');
ell(-5, 24.5, 6, 1.4, 0.8, 1.4, 'glowcap');

# ---- Head on its neck.
part('Head', 'Shell', [ 0, 11, -13 ], 'Neck: reach, bite');
cap([ 0, 11, -12 ], [ 0, 13, -19 ], 3.4, 3, $skin);
ell(0, 13.5, -21, 3.6, 3.2, 3.6, $skin);
cap([ 0, 12, -23 ], [ 0, 11, -25 ], 1.8, 1, 'beak');
both(sub { my $s = shift; box($s * 2.5, 14.5, -23, $s * 2.5, 14.5, -23, 'eye') });

# ---- Four elephantine legs.
mirror(sub {
	for my $l ([ 'Fore', -8 ], [ 'Hind', 9 ]) {
		my ($n, $z) = @$l;
		part(side($n . 'leg'), 'Shell', [ $S * 9, 10, $z ], "$n leg");
		cap([ $S * 9, 10, $z ], [ $S * 10, 1, $z ], 3.2, 3.4, $skin);
		box($S * 8, 0, $z - 3, $S * 12, 0, $z + 2, 'skinDark');
		box($S * (8 + $_), 0, $z - 4, $S * (8 + $_), 0, $z - 4, 'beak') for (0, 2, 4);
	}
});

part('Tail', 'Shell', [ 0, 9, 15 ], 'Tail');
cap([ 0, 9, 15 ], [ 0, 7, 19 ], 1.2, 0.5, $skin);

finish();
