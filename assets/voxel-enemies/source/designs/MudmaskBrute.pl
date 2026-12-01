# Mudmask Brute: the big one that leads a Mudmask band. Broad as a door,
# arms like logs, a huge carved face-shield with tusks and a sun-ray crest of
# leaves, a mantle of leaves over the shoulders, clay war stripes, a grass
# skirt, and a maul: a squared stone lashed to a thick haft.
use strict; use warnings;
use VoxLib;

my $U = 2;
model('MudmaskBrute', voxel => 0.1, unit => $U, desc => 'Huge masked tribesman with a tusked face-shield, a leaf mantle and a stone maul');

color(skin => 120, 86, 60);
color(skinDark => 92, 64, 44);
color(clay => 224, 210, 178);
color(wood => 176, 120, 70);
color(woodDark => 124, 82, 46);
color(teal => 52, 150, 148);
color(orange => 226, 120, 46);
color(red => 176, 54, 40);
color(mouth => 40, 26, 22);
color(tooth => 236, 226, 200);
color(glow => 255, 150, 60, glow => 1);
color(leaf => 76, 150, 60);
color(leafDark => 50, 110, 44);
color(grass => 196, 172, 92);
color(grassDark => 150, 126, 64);
color(rope => 168, 140, 92);
color(haft => 112, 80, 48);
color(stone => 128, 130, 134);
color(stoneDark => 92, 94, 98);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'skinDark' if VoxLib::cellnoise($x, $y, $z, 4, 531) < 0.15;
	return 'skin';
};
my $grass = sub { (VoxLib::noise($_[0], 0, $_[2], 532) < 0.45) ? 'grassDark' : 'grass' };
my $leaf = sub { (VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 533) < 0.45) ? 'leafDark' : 'leaf' };
my $stripes = sub { (int($_[1] / $U / 2) % 3 == 0) ? 'clay' : $skin->(@_) };

# ---- Hips and the grass skirt.
part('Hips', undef, [ 0, 19, 0 ], 'Root: stomp');
ell(0, 19, 0, 8.4, 4.6, 6.4, $skin);
for my $a (0 .. 23) {
	my $r = $a * 15 * 3.14159 / 180;
	my ($sx, $sz) = (sin($r), cos($r));
	cap([ $sx * 8, 19.6, $sz * 6.2 ], [ $sx * 9.4, 10.4 + ($a % 3), $sz * 7.4 ], 1.0, 0.6, $grass);
}
cyl('y', 0, 0, 8.6, 20.4, 21.6, 'rope');

mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 5, 17.6, 0 ], 'Hip');
	cap([ $S * 5, 17.6, 0 ], [ $S * 6, 9.6, -0.6 ], 3.8, 3.2, $skin);
	part(side('Shin'), side('Thigh'), [ $S * 6, 9.6, -0.6 ], 'Knee');
	cap([ $S * 6, 9.6, -0.6 ], [ $S * 6, 2.6, 0.4 ], 3.2, 2.8, $stripes);
	ell($S * 6, 1.6, -1.6, 3.4, 1.7, 4.4, 'skinDark');
});

# ---- Torso: a barrel chest, shoulders like boulders, the leaf mantle.
part('Torso', 'Hips', [ 0, 21.6, 0 ], 'Waist: heave');
cap([ 0, 21.6, 0.4 ], [ 0, 33, 0.8 ], 7.6, 9.4, $skin);
ell(0, 35, 0.6, 12.4, 5, 7.8, $skin);
painting(sub {
	both(sub { my $s = shift; for my $k (0 .. 2) { box($s * (2.6 + $k * 2.2) - 0.4, 24 + $k, -12, $s * (2.6 + $k * 2.2) + 0.4, 32 - $k, -4, 'clay') } });
});
for my $a (0 .. 19) {
	my $r = ($a * 18 + 9) * 3.14159 / 180;
	my ($sx, $sz) = (sin($r), cos($r));
	masked(sub { 1 }, sub {
		cap([ $sx * 7, 39, $sz * 5 ], [ $sx * 13.6, 31.6 + ($a % 2) * 1.4, $sz * 9.4 ], 1.8, 0.5, $leaf);
	});
}

# ---- Head: the great face-shield, tusked, with a crest like sun-rays.
part('Head', 'Torso', [ 0, 38.6, -1 ], 'Neck: roar');
ell(0, 42.4, -0.4, 5.2, 4.8, 5, $skin);
my $mask = sub {
	my ($x, $y, $z) = @_;
	my ($dx, $dy) = (abs($x) / $U, $y / $U);
	return 'red' if $dy > 48;
	return 'teal' if $dy > 46.8 || $dy < 36.8;
	return 'orange' if $dx > 5.2;
	return 'wood';
};
masked(sub { my ($x, $y) = @_; my ($dx, $dy) = (abs($x) / $U, $y / $U); ($dx / 6.6) ** 2 + (($dy - 42.6) / 7) ** 2 <= 1 }, sub {
	box(-6.8, 35.4, -7.4, 6.8, 49.8, -5.4, $mask);
});
both(sub {
	my $s = shift;
	cutting(sub { ell($s * 2.6, 44.2, -6.4, 1.3, 1.0, 1.6) });
	ell($s * 2.6, 44.2, -5.2, 1.2, 0.9, 0.5, 'glow');
	painting(sub { ell($s * 2.6, 44.6, -7.8, 2.4, 1.9, 0.5, 'teal') });
	cap([ $s * 3.6, 38.4, -7.8 ], [ $s * 4.6, 43.4, -9.4 ], 1.1, 0.4, 'tooth');		# tusks
});
painting(sub { box(-3.8, 38.4, -8, 3.8, 40.4, -6.8, 'mouth') });
for my $t (-3 .. 3) { painting(sub { box($t * 1.05 - 0.3, 39.6, -8, $t * 1.05 + 0.3, 40.4, -6.8, 'tooth') }) }
cap([ 0, 45.6, -7.6 ], [ 0, 42.2, -8.6 ], 1.1, 0.8, 'woodDark');				# nose ridge
for my $i (-3 .. 3) {
	my $a = $i * 24 * 3.14159 / 180;
	my @tip = (sin($a) * 9.6, 47.6 + cos($a) * 7.4, 1.6 + abs($i) * 0.5);
	masked(sub { my ($x, $y, $z) = @_; abs($z / $U - (-1 + ($y / $U - 46) * 0.3)) <= 0.7 }, sub {
		cap([ sin($a) * 2, 46.6, -1 ], \@tip, 2.0, 0.4, ($i % 2) ? 'leafDark' : 'leaf');
	});
}

# ---- Arms: like logs, rope wraps at the wrists, fists like stones.
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 11, 35.4, 0.6 ], 'Shoulder');
	cap([ $S * 11, 35.4, 0.6 ], [ $S * 13.4, 25.6, 0 ], 4.0, 3.4, $skin);
	part(side('Forearm'), side('UpperArm'), [ $S * 13.4, 25.6, 0 ], 'Elbow');
	cap([ $S * 13.4, 25.6, 0 ], [ $S * 14.2, 16.4, -1.6 ], 3.4, 3.6, $stripes);
	cyl('y', $S * 14, -1.4, 3.8, 17.6, 19.6, 'rope');
	ell($S * 14.4, 14.4, -2, 3.4, 3.0, 3.4, 'skinDark');
});

# ---- The maul: a thick haft in the right fist, a squared stone lashed on.
part('Maul', 'RightForearm', [ 14.4, 14.4, -2 ], 'Maul grip');
cap([ 14.4, 14.4, 3 ], [ 14.4, 14.4, -18 ], 1.3, 1.5, 'haft');
box(10.6, 10.4, -25.6, 18.2, 18.4, -16.6, sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 534) < 0.35 ? 'stoneDark' : 'stone' });
cutting(sub {
	for my $e ([ 10.6, 10.4 ], [ 18.2, 10.4 ], [ 10.6, 18.4 ], [ 18.2, 18.4 ]) { box($e->[0] - 0.6, $e->[1] - 0.6, -26, $e->[0] + 0.6, $e->[1] + 0.6, -16) }
});
for my $z (-19.6, -22.6) { painting(sub { box(10, 10, $z - 0.6, 19, 19, $z + 0.6, 'rope') }) }

finish();
