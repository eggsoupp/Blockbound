# Blight Cultist: a hooded worshipper of the Corruption. A ragged violet
# robe with tarnished trim and glowing runes, a bone mask, and a gnarled
# staff clutching a corrupted eye-orb.
use strict; use warnings;
use VoxLib;

model('BlightCultist', voxel => 0.2, desc => 'Hooded Corruption cultist with a bone mask and a staff holding a corrupted eye-orb');

color(robe => 70, 38, 100);
color(robeDark => 42, 22, 64);
color(trim => 156, 116, 46);
color(mask => 222, 212, 192);
color(eye => 210, 100, 255, glow => 1);
color(skin => 122, 104, 134);
color(staff => 72, 52, 40);
color(staffDark => 46, 32, 26);
color(orb => 176, 70, 255, glow => 1);
color(orbCore => 255, 214, 255, glow => 1);
color(rune => 196, 90, 255, glow => 1);

my $robe = sub {
	my ($x, $y, $z) = @_;
	return 'trim' if $y == 3 || $y == 4;
	return 'rune' if $z < -5 && $y > 6 && $y < 20 && abs($x) <= 1 && $y % 4 == 0;
	return VoxLib::cellnoise($x, $y, $z, 2, 31) < 0.3 ? 'robeDark' : 'robe';
};

# ---- Robe: the skirt to the floor, tattered at the hem.
part('Robe', undef, [ 0, 12, 0 ], 'Root: sway');
cap([ 0, 22, 0 ], [ 0, 1, 0 ], 5, 8, $robe, flat => 1);
cutting(sub {
	for my $a (0 .. 23) {
		my $r = $a * 15 * 3.14159 / 180;
		my $n = int(VoxLib::noise($a, 1, 9, 2) * 3);
		box(sin($r) * 6.5, 0, cos($r) * 6.5, sin($r) * 8.5, $n, cos($r) * 8.5);
	}
});

# ---- Torso: chest, mantle and belt.
part('Torso', 'Robe', [ 0, 22, 0 ], 'Waist');
cap([ 0, 22, 0 ], [ 0, 31, -1 ], 5.2, 6, $robe);
ell(0, 31, 0, 7.5, 3, 5.5, 'robeDark');
painting(sub { box(-7, 23, -7, 7, 24, 7, 'trim') });

# ---- Head: hood, bone mask, glowing eye holes.
part('Head', 'Torso', [ 0, 33, -1 ], 'Neck');
ell(0, 37, 0, 4.6, 5, 4.6, 'robeDark');
cap([ 0, 41, 1 ], [ 0, 44, 4 ], 1.6, 0.4, 'robeDark');
cutting(sub { ell(0, 36, -4, 3, 3.6, 2) });
ell(0, 36, -2.6, 2.8, 3.4, 1.4, 'mask');
both(sub { my $s = shift; box($s * 1, 36, -4, $s * 1, 37, -4, 'eye') });
box(0, 34, -4, 0, 34, -4, 'robeDark');

# ---- Arms: wide sleeves; the right hand holds the staff.
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 6.5, 30, -0.5 ], 'Shoulder');
	cap([ $S * 6.5, 30, -0.5 ], [ $S * 7.5, 23, -2 ], 1.8, 3, $robe);
	part(side('Forearm'), side('UpperArm'), [ $S * 7.5, 23, -2 ], 'Elbow');
	cap([ $S * 7.5, 23, -2 ], [ $S * 7.5, 20, -5 ], 2.8, 2.2, $robe);
	ell($S * 7.5, 18.5, -5.5, 1.3, 1.3, 1.3, 'skin');
});

# ---- Staff: in the right fist, from near the floor to above the head.
part('Staff', 'RightForearm', [ 7.5, 18.5, -5.5 ], 'Staff grip');
cap([ 7.5, 1, -5.5 ], [ 7.5, 40, -5.5 ], 0.8, 0.8, sub { $_[1] % 7 == 0 ? 'staffDark' : 'staff' });
for my $a (0, 120, 240) {
	my $r = $a * 3.14159 / 180;
	chain([ [ 7.5, 39, -5.5 ], [ 7.5 + sin($r) * 2.6, 42, -5.5 + cos($r) * 2.6 ], [ 7.5 + sin($r) * 1.4, 46, -5.5 + cos($r) * 1.4 ] ], [ 0.7, 0.6, 0.4 ], 'staffDark');
}
ell(7.5, 43, -5.5, 2.2, 2.2, 2.2, 'orb');
ell(7.5, 43, -7.4, 0.9, 0.9, 0.6, 'orbCore');

finish();
