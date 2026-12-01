# Snowman: a living snowman of the Snow biome, rebuilt with a rig. Three
# packed snowballs (Base, Body, Head: each its own part, so it squashes and
# wobbles as it skates), coal eyes with a cold blue glint, a coal grin and
# coal buttons, a carrot nose, a battered top hat on its own joint, a knitted
# striped scarf whose tails flap, and twig arms with twig fingers.
use strict; use warnings;
use VoxLib;

my $U = 2;
model('Snowman', voxel => 0.1, unit => $U, desc => 'Living snowman with a top hat, a striped scarf, twig arms, coal eyes and a carrot nose');

color(snow => 240, 246, 252);
color(snowShade => 206, 220, 236);
color(snowDeep => 178, 196, 220);
color(coal => 34, 34, 40);
color(glint => 150, 220, 255, glow => 1);
color(carrot => 236, 120, 40);
color(carrotDark => 196, 86, 30);
color(hat => 44, 40, 48);
color(hatBand => 168, 40, 46);
color(scarf => 196, 46, 52);
color(scarfLight => 240, 226, 214);
color(twig => 104, 74, 48);
color(twigDark => 76, 52, 34);

# Packed snow: brighter on top, shaded underneath, a few darker clumps.
my $snow = sub {
	my ($x, $y, $z, $cy, $r) = @_;
	return sub {
		my ($x, $y, $z) = @_;
		my $h = ($y / $U - $cy) / $r;
		return 'snowDeep' if $h < -0.62;
		return 'snowShade' if $h < -0.2 || VoxLib::cellnoise($x, $y, $z, 3, 591) < 0.1;
		return 'snow';
	};
};

# ---- Base: the bottom snowball.
part('Base', undef, [ 0, 8, 0 ], 'Root: skate');
ell(0, 8, 0, 9.2, 8.2, 8.8, $snow->(0, 0, 0, 8, 8.2));

# ---- Body: the middle ball, coal buttons, the scarf round the neck.
part('Body', 'Base', [ 0, 15, 0 ], 'Waist: wobble');
ell(0, 21, 0, 7.2, 6.4, 6.8, $snow->(0, 0, 0, 21, 6.4));
for my $b ([ 22.4, -6.8 ], [ 19.8, -7.0 ], [ 17.2, -6.4 ]) { ell(0, $b->[0], $b->[1], 0.9, 0.9, 0.6, 'coal') }
my $knit = sub { (int($_[1] / $U * 1.6) % 2) ? 'scarf' : 'scarfLight' };
cyl('y', 0, 0, 5.6, 25.6, 27.6, sub { (int(($_[0] + $_[2]) / $U) % 3) ? 'scarf' : 'scarfLight' });

# ---- ScarfTail: the knot and the two tails hanging down the front-right.
part('ScarfTail', 'Body', [ 2.6, 26, -4.6 ], 'Scarf: flap');
ell(2.6, 26.2, -5, 1.4, 1.2, 1.0, 'scarf');
masked(sub { abs($_[2] / $U + 5.6) <= 0.6 }, sub {
	cap([ 2.6, 25.6, -5.6 ], [ 3.6, 17.6, -5.6 ], 1.3, 1.1, $knit);
	cap([ 3.4, 25.6, -5.6 ], [ 5.6, 19.6, -5.6 ], 1.1, 0.9, $knit);
});

# ---- Head: the top ball, coal eyes with a glint, a coal grin, the carrot.
part('Head', 'Body', [ 0, 27, 0 ], 'Neck: bob');
ell(0, 31.4, 0, 5.4, 5.0, 5.2, $snow->(0, 0, 0, 31.4, 5.0));
both(sub {
	my $s = shift;
	ell($s * 1.8, 32.6, -4.6, 0.85, 0.85, 0.6, 'coal');
	ell($s * 1.6, 32.9, -5.1, 0.3, 0.3, 0.25, 'glint');
});
for my $k (-3 .. 3) {
	my $x = $k * 0.95;
	ell($x, 29.6 + ($k * $k) * 0.12, -4.9 + abs($k) * 0.25, 0.45, 0.45, 0.4, 'coal');
}
chain([ [ 0, 31.2, -4.6 ], [ 0, 31.0, -7.4 ], [ 0, 30.6, -9.6 ] ], [ 1.0, 0.7, 0.3 ], sub { int(-$_[2] / $U) % 2 ? 'carrot' : 'carrotDark' });

# ---- Hat: a battered top hat, tipped back a little.
part('Hat', 'Head', [ 0, 35.6, 0.4 ], 'Hat: flop');
cyl('y', 0, 0.4, 5.2, 35.4, 36.2, 'hat');
cyl('y', 0, 0.6, 3.6, 36.2, 42.2, 'hat');
cyl('y', 0, 0.6, 3.7, 36.6, 37.8, 'hatBand');
cutting(sub { ell(2.6, 41.2, -2.2, 1.0, 1.0, 1.0) });		# a dent

# ---- Arms: twigs from the sides of the body, with twig fingers.
mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 6.4, 23, 0 ], 'Shoulder');
	cap([ $S * 6, 23, 0 ], [ $S * 11, 25.4, -0.6 ], 0.7, 0.55, 'twig');
	part(side('Forearm'), side('UpperArm'), [ $S * 11, 25.4, -0.6 ], 'Elbow');
	cap([ $S * 11, 25.4, -0.6 ], [ $S * 15.4, 27.6, -1.6 ], 0.55, 0.45, 'twig');
	cap([ $S * 13, 26.4, -1 ], [ $S * 13.8, 29, -1.4 ], 0.4, 0.3, 'twigDark');	# a side twig
	for my $f ([ 17.6, 29.6, -1.6 ], [ 17.8, 27.4, -2.6 ], [ 16.8, 26, -1.6 ]) {
		cap([ $S * 15.4, 27.6, -1.6 ], [ $S * $f->[0], $f->[1], $f->[2] ], 0.4, 0.25, 'twigDark');
	}
});

finish();
