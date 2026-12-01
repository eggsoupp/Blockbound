# Rockjaw Mole: a giant cave mole. Brown fur, a pink star nose, tiny eyes,
# buck teeth, shovel hands with long stone claws, and a back armoured with
# stone plates that still have ore glinting in them.
use strict; use warnings;
use VoxLib;

model('RockjawMole', voxel => 0.2, desc => 'Giant cave mole with a star nose, shovel claws and a back of ore-studded stone plates');

color(fur => 98, 74, 60);
color(furDark => 66, 48, 40);
color(nose => 242, 132, 152);
color(claw => 214, 204, 184);
color(plate => 124, 120, 114);
color(plateDark => 88, 86, 84);
color(ore => 255, 192, 72, glow => 1);
color(eye => 18, 16, 20);
color(tooth => 246, 238, 214);

my $fur = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 61) < 0.3 ? 'furDark' : 'fur' };
my $plates = sub {
	my ($x, $y, $z) = @_;
	return 'ore' if VoxLib::noise($x, $y, $z, 7) < 0.03;
	return 'plateDark' if ($z + 60) % 7 == 0 || abs($x) % 6 == 0;
	return 'plate';
};

# ---- Body: round, stone-plated back.
part('Body', undef, [ 0, 14, 0 ], 'Root body: waddle, burrow');
ell(0, 15, 2, 10, 10, 14, $fur);
masked(sub { $_[1] >= 17 }, sub { ell(0, 15, 2, 11, 11, 15, $plates) });

# ---- Head: pointed snout, star nose, beady eyes, buck teeth.
part('Head', 'Body', [ 0, 15, -12 ], 'Head: sniff');
cap([ 0, 16, -13 ], [ 0, 12, -25 ], 7, 3, $fur);
ell(0, 12, -27, 2.3, 2.3, 1.5, 'nose');
for my $a (0, 60, 120, 180, 240, 300) {
	my $r = $a * 3.14159 / 180;
	cap([ 0, 12, -27 ], [ sin($r) * 3, 12 + cos($r) * 3, -28 ], 0.6, 0.4, 'nose');
}
both(sub { my $s = shift; box($s * 3, 17, -19, $s * 3, 17, -19, 'eye') });
box(-1, 9, -24, 1, 11, -23, 'tooth');

# ---- Arms: shovel hands with long claws.
mirror(sub {
	part(side('Arm'), 'Body', [ $S * 8, 12, -10 ], 'Shoulder: dig');
	cap([ $S * 8, 12, -10 ], [ $S * 11, 6, -15 ], 3.2, 3, $fur);
	part(side('Claw'), side('Arm'), [ $S * 11, 6, -15 ], 'Wrist: rake');
	ell($S * 12, 5, -17, 3.6, 2, 4, 'furDark');
	for my $f (-2 .. 2) {
		cap([ $S * (12 + $f), 4, -19 ], [ $S * (12 + $f * 1.3), 1, -25 ], 0.8, 0.4, 'claw');
	}

	part(side('Hindleg'), 'Body', [ $S * 7, 10, 12 ], 'Hip');
	cap([ $S * 7, 10, 12 ], [ $S * 8, 2, 12 ], 2.8, 2.6, $fur);
	ell($S * 8, 1, 11, 2.6, 1, 3.5, 'furDark');
	cap([ $S * (8 + $_), 0.5, 8 ], [ $S * (8 + $_), 0, 6.5 ], 0.5, 0.3, 'claw') for (-1, 0, 1);
});

# ---- Tail.
part('Tail', 'Body', [ 0, 12, 16 ], 'Tail');
cap([ 0, 12, 16 ], [ 0, 10, 22 ], 1.4, 0.6, 'nose');

finish();
