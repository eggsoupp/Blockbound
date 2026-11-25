# Mudmask: a small, stocky tribesman of the Plains and lake shores who hides
# behind a big carved wooden face-shield: painted teal and orange, a wide
# toothy grin, round eye holes lit from behind, and a crest of broad leaves.
# Mud-brown skin with clay stripes, a grass skirt, a bone-bead necklace, grass
# armbands, and a stone-tipped spear with a feather tuft.
use strict; use warnings;
use VoxLib;

my $U = 2;
model('Mudmask', voxel => 0.1, unit => $U, desc => 'Stocky mud-skinned tribesman behind a painted wooden face-shield with a leaf crest, a grass skirt and a stone spear');

color(skin => 128, 92, 64);
color(skinDark => 98, 70, 48);
color(clay => 222, 208, 176);
color(wood => 182, 126, 74);
color(woodDark => 132, 88, 50);
color(teal => 52, 150, 148);
color(orange => 226, 120, 46);
color(mouth => 40, 26, 22);
color(tooth => 236, 226, 200);
color(glow => 190, 255, 120, glow => 1);
color(leaf => 76, 150, 60);
color(leafDark => 50, 110, 44);
color(grass => 196, 172, 92);
color(grassDark => 150, 126, 64);
color(bone => 232, 224, 200);
color(bead => 176, 60, 46);
color(shaft => 120, 86, 52);
color(stone => 120, 124, 128);
color(stoneDark => 88, 92, 96);
color(feather => 220, 80, 60);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'skinDark' if VoxLib::cellnoise($x, $y, $z, 3, 521) < 0.15;
	return 'skin';
};
my $grass = sub { (VoxLib::noise($_[0], 0, $_[2], 522) < 0.45) ? 'grassDark' : 'grass' };
my $stripes = sub {
	my ($x, $y, $z) = @_;
	return (int($y / $U) % 4 == 0) ? 'clay' : $skin->($x, $y, $z);
};

# ---- Hips: a grass skirt over the waist, a rope belt.
part('Hips', undef, [ 0, 11.4, 0 ], 'Root: bounce');
ell(0, 11.4, 0, 3.8, 2.4, 3.0, $skin);
for my $a (0 .. 17) {
	my $r = $a * 20 * 3.14159 / 180;
	my ($sx, $sz) = (sin($r), cos($r));
	cap([ $sx * 3.6, 11.6, $sz * 2.9 ], [ $sx * 4.4, 6.4 + ($a % 3) * 0.5, $sz * 3.5 ], 0.6, 0.4, $grass);
}
cyl('y', 0, 0, 3.9, 11.8, 12.4, 'grassDark');

# ---- Legs: short and sturdy, clay-striped, wide bare feet.
mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 2.2, 10.4, 0 ], 'Hip');
	cap([ $S * 2.2, 10.4, 0 ], [ $S * 2.6, 5.8, -0.4 ], 1.6, 1.35, $skin);
	part(side('Shin'), side('Thigh'), [ $S * 2.6, 5.8, -0.4 ], 'Knee');
	cap([ $S * 2.6, 5.8, -0.4 ], [ $S * 2.6, 1.6, 0.2 ], 1.35, 1.15, $stripes);
	ell($S * 2.6, 0.9, -0.9, 1.7, 0.95, 2.3, 'skinDark');
});

# ---- Torso: a round belly, broad shoulders, a bone-bead necklace.
part('Torso', 'Hips', [ 0, 12.8, 0 ], 'Waist');
cap([ 0, 12.8, 0.2 ], [ 0, 18, 0.6 ], 3.4, 3.8, $skin);
ell(0, 14.4, -1.0, 3.1, 2.9, 2.6, $skin);
ell(0, 18.2, 0.4, 4.4, 1.9, 3.0, $skin);
painting(sub { both(sub { my $s = shift; box($s * 1.4 - 0.25, 13, -4, $s * 1.4 + 0.25, 17.4, -1, 'clay') }) });	# chest stripes
for my $k (-4 .. 4) {
	my $r = $k * 17 * 3.14159 / 180;
	ell(sin($r) * 3.0, 18.4 - cos($r) * 1.4 + 0.2 * abs($k), -2.6 - cos($r) * 0.5, 0.45, 0.45, 0.45, ($k % 2) ? 'bead' : 'bone');
}
cap([ 0, 16.4, -3.4 ], [ 0, 15.2, -3.6 ], 0.5, 0.35, 'bone');	# a tooth pendant

# ---- Head: mud-brown behind, the face-shield in front, a crest of leaves.
part('Head', 'Torso', [ 0, 19.6, 0 ], 'Neck: bob');
ell(0, 22.8, 0.2, 3.4, 3.3, 3.2, $skin);
# The shield: a rounded slab, painted in bands.
my $mask = sub {
	my ($x, $y, $z) = @_;
	my ($dx, $dy) = (abs($x) / $U, $y / $U);
	return 'teal' if $dy > 25.4;
	return 'orange' if $dy > 24.8 || ($dx > 3.2 && $dy > 20);
	return 'woodDark' if $dx > 3.6;
	return 'wood';
};
masked(sub { my ($x, $y) = @_; my ($dx, $dy) = (abs($x) / $U, $y / $U); ($dx / 4.1) ** 2 + (($dy - 22.8) / 4.7) ** 2 <= 1 }, sub {
	box(-4.2, 18, -4.6, 4.2, 27.6, -3.2, $mask);
});
both(sub {
	my $s = shift;
	cutting(sub { ell($s * 1.7, 23.6, -4, 0.95, 0.95, 1.2) });		# eye holes
	ell($s * 1.7, 23.6, -3.1, 0.9, 0.9, 0.4, 'glow');			# lit from behind
	painting(sub { ell($s * 1.7, 23.6, -4.4, 1.6, 1.6, 0.4, 'teal') });	# painted rings
	ell($s * 3.0, 21.0, -4.4, 0.6, 0.6, 0.3, 'orange');			# cheek studs
});
painting(sub { box(-2.6, 19.6, -5, 2.6, 21.0, -4.2, 'mouth') });		# the grin
for my $t (-2 .. 2) {
	painting(sub { box($t * 1.0 - 0.25, 20.5, -5, $t * 1.0 + 0.25, 21.0, -4.2, 'tooth') });
	painting(sub { box($t * 1.0 + 0.25, 19.6, -5, $t * 1.0 + 0.75, 20.0, -4.2, 'tooth') }) if $t < 2;
}
cap([ 0, 24, -4.8 ], [ 0, 22, -5.4 ], 0.7, 0.5, 'woodDark');			# carved nose
# The crest: five broad leaves fanned up and back.
for my $i (-2 .. 2) {
	my $a = $i * 26 * 3.14159 / 180;
	my @tip = (sin($a) * 6.4, 27.6 + cos($a) * 5.6, 1.8 + abs($i) * 0.4);
	masked(sub { my ($x, $y, $z) = @_; abs($z / $U - (-0.6 + ($y / $U - 26) * 0.32)) <= 0.5 }, sub {
		cap([ sin($a) * 1.2, 26.6, -0.6 ], \@tip, 1.5, 0.3, ($i % 2) ? 'leafDark' : 'leaf');
	});
}

# ---- Arms: stocky, grass bands at the biceps, wide hands.
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 4.2, 17.8, 0.4 ], 'Shoulder');
	cap([ $S * 4.2, 17.8, 0.4 ], [ $S * 5.2, 13.6, 0 ], 1.45, 1.2, $skin);
	cyl('y', $S * 4.8, 0.2, 1.5, 15.6, 16.4, $grass);
	part(side('Forearm'), side('UpperArm'), [ $S * 5.2, 13.6, 0 ], 'Elbow');
	cap([ $S * 5.2, 13.6, 0 ], [ $S * 5.5, 9.6, -1 ], 1.2, 1.1, $stripes);
	ell($S * 5.6, 8.7, -1.3, 1.35, 1.25, 1.35, 'skinDark');
});

# ---- The spear: held upright in the right fist, a stone head, a feather tuft.
part('Spear', 'RightForearm', [ 5.6, 8.7, -1.3 ], 'Spear grip');
cap([ 5.6, 3.6, -1.3 ], [ 5.6, 24, -1.3 ], 0.45, 0.45, 'shaft');
masked(sub { abs($_[0] / $U - 5.6) <= 0.6 }, sub {
	prism('x', [ [ -1.3, 24 ], [ -2.6, 26 ], [ -1.3, 30 ], [ 0, 26 ] ], 4.8, 6.4, sub { $_[2] / $U < -1.5 ? 'stoneDark' : 'stone' });
});
cyl('y', 5.6, -1.3, 0.7, 23.2, 24, 'grassDark');
chain([ [ 5.6, 23.4, -1.3 ], [ 6.4, 22, -0.6 ], [ 6.8, 20.6, -0.2 ] ], [ 0.5, 0.45, 0.3 ], 'feather');

finish();
