# Goblin Ogre: the brute that lumbers along with a goblin pack. A great
# grey-olive belly, a small bald head sunk low between huge shoulders with a
# heavy brow, little red eyes, an underbite with two tusks and a topknot; a
# hide shoulder pad, leather wraps on the forearms, a fur-trimmed loincloth,
# and a studded log club dragged in the right fist.
use strict; use warnings;
use VoxLib;

my $U = 2;
model('GoblinOgre', voxel => 0.1, unit => $U, desc => 'Huge pot-bellied ogre with tusks, a topknot, a hide shoulder pad and a studded log club');

color(skin => 130, 142, 104);
color(skinDark => 98, 108, 78);
color(belly => 160, 164, 126);
color(eye => 255, 80, 50, glow => 1);
color(mouth => 46, 30, 26);
color(tusk => 236, 226, 196);
color(hair => 40, 34, 30);
color(hide => 132, 92, 56);
color(hideDark => 96, 66, 40);
color(fur => 150, 128, 98);
color(furDark => 112, 94, 70);
color(strap => 70, 46, 30);
color(wood => 110, 76, 46);
color(woodDark => 80, 54, 32);
color(iron => 140, 140, 146);
color(nail => 64, 56, 48);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'skinDark' if VoxLib::cellnoise($x, $y, $z, 4, 511) < 0.14;
	return 'skin';
};
my $fur = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 512) < 0.4 ? 'furDark' : 'fur' };
my $hide = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 513) < 0.3 ? 'hideDark' : 'hide' };

# ---- Hips: a hide loincloth with a fur trim, a belt.
part('Hips', undef, [ 0, 23, 1 ], 'Root: lumber');
ell(0, 23, 1, 10, 6, 8, $hide);
prism('x', [ [ -7.6, 21 ], [ -8.4, 21 ], [ -8.8, 11 ], [ -6.4, 12.4 ] ], -5, 5, $hide);		# front flap
prism('x', [ [ 8, 21 ], [ 9, 21 ], [ 9.6, 12 ], [ 7.4, 13 ] ], -6, 6, $hide);			# back flap
cyl('y', 0, 1, 10.4, 25.4, 27, 'strap');
ell(0, 18.4, 1, 10.4, 1.6, 8.4, $fur);			# fur trim

# ---- Legs: short, thick, toes like stumps.
mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 6.5, 21, 1 ], 'Hip');
	cap([ $S * 6.5, 21, 1 ], [ $S * 8, 11, -0.6 ], 5.2, 4.4, $skin);
	part(side('Shin'), side('Thigh'), [ $S * 8, 11, -0.6 ], 'Knee');
	cap([ $S * 8, 11, -0.6 ], [ $S * 8, 3.4, 0.8 ], 4.2, 3.8, $skin);
	ell($S * 8, 1.8, -1.4, 4.4, 2.2, 5.6, 'skinDark');
	for my $t (-1, 0, 1) {
		ell($S * 8 + $t * 2.4, 1.2, -6.4, 1.1, 1.2, 1.2, 'skinDark');
		rbox($S * 8 + $t * 2.4 - 0.4, 0, -7.6, $S * 8 + $t * 2.4 + 0.4, 0.8, -7.4, 'nail');
	}
	cyl('y', $S * 8, 0.6, 4.3, 5.4, 6.6, 'strap');		# a wrap above the ankle
});

# ---- Torso: the great belly, the chest, the hunch.
part('Torso', 'Hips', [ 0, 26, 1 ], 'Waist: heave');
ell(0, 31, -1.6, 11, 9, 9.6, $skin);
ell(0, 30.4, -3.4, 8.6, 7.2, 7.8, 'belly');
ell(0, 40, 1.4, 12, 7.4, 9, $skin);					# chest
ell(0, 42.4, 5, 9, 6, 6.4, 'skinDark');				# hunch
both(sub { my $s = shift; ell($s * 9.6, 42, 1.6, 5.4, 5.2, 5.6, $skin) });	# shoulders
rbox(-0.6, 30.5, -11.4, 0.6, 31.5, -11, 'skinDark');	# belly button
cap([ -11, 44, -2 ], [ 9, 27, -9 ], 0.9, 0.9, 'strap');	# a strap across the chest
cap([ -11, 44, 6 ], [ 9, 27, 8.6 ], 0.9, 0.9, 'strap');

# ---- Head: small, low and forward; brow, little red eyes, tusks, topknot.
part('Head', 'Torso', [ 0, 44, -3.4 ], 'Neck: roar');
ell(0, 48, -6.6, 5.2, 5.4, 5.2, $skin);
cap([ -4, 50.2, -10.8 ], [ 4, 50.2, -10.8 ], 1.5, 1.5, 'skinDark');	# brow
ell(0, 47.6, -11.4, 1.8, 1.5, 1.3, 'skinDark');				# flat nose
both(sub {
	my $s = shift;
	ell($s * 2.1, 49.2, -10.6, 0.75, 0.55, 0.45, 'eye');
	ell($s * 5.0, 48.4, -6.2, 1.1, 1.7, 1.5, $skin);			# ears
});
ell(0, 44.8, -8.6, 4.8, 2.8, 4.4, $skin);					# jaw, an underbite
painting(sub { box(-3.2, 45.6, -14, 3.2, 46.2, -10, 'mouth') });
both(sub { my $s = shift; cap([ $s * 2.6, 45.4, -12.6 ], [ $s * 3.1, 49.4, -13.4 ], 0.9, 0.4, 'tusk') });
cap([ 0, 52.8, -6 ], [ 0, 55, -4.4 ], 1.5, 1.1, 'hair');		# topknot
chain([ [ 0, 55, -4.4 ], [ 0, 54, -1.6 ], [ 0.6, 51, 0.4 ] ], [ 0.9, 0.7, 0.5 ], 'hair');
cyl('y', 0, -5.2, 1.6, 53.4, 53.9, 'strap');

# ---- Arms: huge, the forearms thicker than the upper arms, fists like rocks.
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 11.6, 42, 1.4 ], 'Shoulder');
	cap([ $S * 11.6, 42, 1.4 ], [ $S * 14.6, 30.4, 0 ], 4.8, 4.0, $skin);
	part(side('Forearm'), side('UpperArm'), [ $S * 14.6, 30.4, 0 ], 'Elbow');
	cap([ $S * 14.6, 30.4, 0 ], [ $S * 15.8, 19.4, -2 ], 4.2, 4.8, $skin);
	cyl('y', $S * 15.4, -1.4, 5.0, 21.6, 25.6, sub { (int($_[1] / $U) % 2) ? 'hide' : 'hideDark' });	# wraps
	ell($S * 16.2, 16.6, -2.6, 4.4, 3.8, 4.2, 'skinDark');		# fist
});
# A hide pad on the left shoulder, fur along its edge.
use_part('LeftUpperArm');
ell(-12.6, 44.4, 1.4, 6, 3.4, 6, $hide);
painting(sub { ell(-12.6, 42.6, 1.4, 6.2, 1.6, 6.2, $fur) });
for my $k (-1, 1) { cap([ -13.4, 46.6, 1.4 + $k * 2.6 ], [ -15, 49.4, 1.4 + $k * 3.4 ], 0.8, 0.3, 'nail') }

# ---- The club: a studded log, held low and forward in the right fist.
part('Club', 'RightForearm', [ 16.2, 16.6, -2.6 ], 'Club grip');
cap([ 16.2, 17.6, 1.6 ], [ 16.2, 15.4, -6 ], 1.5, 1.7, 'woodDark');
cap([ 16.2, 15.4, -6 ], [ 16.2, 9.6, -24 ], 2.4, 4.4, sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 514) < 0.4 ? 'woodDark' : 'wood' });
cap([ 16.2, 14.2, -9.4 ], [ 16.2, 14.0, -9.4 ], 2.8, 2.8, 'iron');	# a band
for my $t (13, 16, 19, 22) {
	for my $a (0 .. 5) {
		my $r = ($a * 60 + $t * 23) * 3.14159 / 180;
		my $rad = 2.4 + ($t - 6) / 18 * 2;
		my ($dy, $dx) = (cos($r) * $rad, sin($r) * $rad);
		my $cy = 15.4 - ($t - 6) / 18 * 5.8;
		cap([ 16.2 + $dx * 0.9, $cy + $dy * 0.9, -$t ], [ 16.2 + $dx * 1.35, $cy + $dy * 1.35, -$t ], 0.7, 0.3, 'iron');
	}
}

finish();
