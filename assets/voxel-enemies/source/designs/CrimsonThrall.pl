# Crimson Thrall: a hunched, hooded husk the Crimson has taken over. Pale
# flesh in bloody rags, ribs split open on a glowing heart-vein, and two
# long whip tendrils for forearms, each ending in a bone hook.
use strict; use warnings;
use VoxLib;

model('CrimsonThrall', voxel => 0.2, desc => 'Hunched hooded husk of the Crimson with whip tendrils for arms and bone hooks');

color(skin => 200, 132, 126);
color(skinDark => 146, 74, 78);
color(rag => 84, 26, 36);
color(ragDark => 50, 14, 24);
color(tendril => 190, 32, 54);
color(tendrilDark => 124, 16, 36);
color(bone => 232, 220, 196);
color(eye => 255, 70, 60, glow => 1);
color(vein => 255, 90, 90, glow => 1);
color(mouth => 40, 6, 12);

my $rags = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 3) < 0.35 ? 'ragDark' : 'rag' };
my $whip = sub {
	my ($x, $y, $z) = @_;
	return 'vein' if VoxLib::noise($x, $y, $z, 5) < 0.06;
	return ($y % 3 == 0) ? 'tendrilDark' : 'tendril';
};

# ---- Hips: pelvis and a ragged loincloth.
part('Hips', undef, [ 0, 20, 0 ], 'Root: hips');
ell(0, 20, 0, 5, 3, 3.6, $rags);
prism('x', [ [ -4, 21 ], [ 4, 21 ], [ 3, 11 ], [ -3, 11 ] ], -3.5, 3.5, $rags);
cutting(sub {
	for my $x (-4 .. 4) { my $n = int(VoxLib::noise($x, 2, 2, 6) * 4); box($x, 11, -5, $x, 11 + $n, 5) }
});

mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 3, 19, 0 ], 'Hip');
	cap([ $S * 3, 19, 0 ], [ $S * 3.5, 10, -1.5 ], 2.2, 1.8, 'skin');
	ell($S * 3.5, 10, -1.5, 1.9, 1.9, 1.9, 'skinDark');
	part(side('Shin'), side('Thigh'), [ $S * 3.5, 10, -1.5 ], 'Knee');
	cap([ $S * 3.5, 10, -1.5 ], [ $S * 3.5, 2, 0.5 ], 1.7, 1.5, 'skinDark');
	box($S * 2, 0, -3, $S * 5, 1, 2, 'skinDark');
	cap([ $S * (2.5 + $_), 0.5, -3 ], [ $S * (2.5 + $_), 0, -4.5 ], 0.5, 0.3, 'bone') for (0, 1.2, 2.4);
});

# ---- Torso: hunched over, hump on the back, ribs split on a glowing vein.
part('Torso', 'Hips', [ 0, 22, 0 ], 'Waist: hunch');
cap([ 0, 22, 0 ], [ 0, 32, -4 ], 4.6, 6.2, 'skin');
ell(0, 31, 1, 6, 5, 5, 'skin');
masked(sub { $_[2] > -2 || $_[1] > 33 }, sub { ell(0, 31, 0, 6.6, 6, 6, $rags) });
cutting(sub { box(-2, 25, -11, 2, 30, -7) });
ell(0, 27.5, -6, 1.8, 2, 1.2, 'vein');
both(sub { my $s = shift; box($s * 3, $_, -9, $s * 2, $_, -8, 'bone') for (25, 27, 29) });
cap([ 0, 34, 2 ], [ 0, 35, 4 ], 1, 0.4, 'bone');

# ---- Head: hanging forward under a hood, glowing eyes, a slit maw.
part('Head', 'Torso', [ 0, 35, -6 ], 'Neck');
ell(0, 35, -9, 3.4, 3.8, 3.4, 'skin');
masked(sub { $_[2] > -11 || $_[1] > 37 }, sub { ell(0, 36, -8, 4.2, 4.6, 4.3, $rags) });
cap([ 0, 39, -6 ], [ 0, 41, -2 ], 1.6, 0.5, 'ragDark');
both(sub { my $s = shift; ell($s * 1.4, 36, -12, 0.7, 0.7, 0.7, 'eye') });
box(0, 32, -12.5, 0, 34.5, -11, 'mouth');
box(-1, 33, -12, 1, 33, -12, 'bone');

# ---- Arms: thin upper arms; the forearms are tendrils in two parts so the
# lash can crack (Tendril bends first, Whip follows).
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 6, 32, -3 ], 'Shoulder');
	ell($S * 6, 32.5, -3, 2.6, 2.4, 2.6, $rags);
	cap([ $S * 6, 32, -3 ], [ $S * 8, 24, -5 ], 2, 1.7, 'skin');

	part(side('Tendril'), side('UpperArm'), [ $S * 8, 24, -5 ], 'Elbow: tendril root');
	chain([ [ $S * 8, 24, -5 ], [ $S * 9, 18, -7 ], [ $S * 9, 14, -7 ] ], [ 1.8, 1.5, 1.3 ], $whip);

	part(side('Whip'), side('Tendril'), [ $S * 9, 14, -7 ], 'Whip: lower tendril and hook');
	chain([ [ $S * 9, 14, -7 ], [ $S * 9, 9, -6 ], [ $S * 8.5, 5, -4 ] ], [ 1.3, 1.1, 0.8 ], $whip);
	chain([ [ $S * 8.5, 5, -4 ], [ $S * 8.5, 2.5, -6 ], [ $S * 8.5, 3, -8.5 ], [ $S * 8.5, 5, -9 ] ], [ 0.9, 0.7, 0.5, 0.3 ], 'bone');
});

finish();
