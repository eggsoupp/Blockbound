# Frost Titan: a giant of rock and glacier ice from the Tundra. Ice plates
# over a stone body, a white fur mantle and loincloth, a jagged ice crown,
# cold glowing eyes, and a glacier club as long as a man is tall. A rare
# giant, out more in a blizzard.
use strict; use warnings;
use VoxLib;

model('FrostTitan', voxel => 0.2, desc => 'Giant of rock and glacier ice with a fur mantle, an ice crown and a glacier club');

color(ice => 152, 208, 242);
color(iceDeep => 98, 152, 212);
color(iceGlow => 212, 246, 255, glow => 1);
color(rock => 112, 122, 142);
color(rockDark => 80, 88, 106);
color(fur => 232, 238, 246);
color(furShade => 196, 206, 222);
color(eye => 110, 240, 255, glow => 1);
color(wood => 92, 76, 64);

my $body = sub {
	my ($x, $y, $z) = @_;
	my $n = VoxLib::cellnoise($x, $y, $z, 4, 321);
	return 'iceGlow' if VoxLib::noise($x, $y, $z, 322) < 0.015;
	return $n < 0.35 ? 'ice' : $n < 0.55 ? 'iceDeep' : $n < 0.8 ? 'rock' : 'rockDark';
};
my $fur = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 323) < 0.3 ? 'furShade' : 'fur' };

# ---- Hips: the loincloth.
part('Hips', undef, [ 0, 40, 0 ], 'Root: stride');
ell(0, 40, 0, 11, 5, 8, $body);
prism('x', [ [ -9, 38 ], [ 9, 38 ], [ 7, 24 ], [ -7, 24 ] ], -9, 9, $fur);

# ---- Torso: barrel chest, fur mantle.
part('Torso', 'Hips', [ 0, 44, 0 ], 'Waist');
cap([ 0, 44, 0 ], [ 0, 66, -2 ], 12, 15, $body);
ell(0, 72, 0, 18, 6, 11, $fur);

# ---- Head: crowned with ice, glowing eyes.
part('Head', 'Torso', [ 0, 76, -4 ], 'Neck: roar');
ell(0, 82, -5, 7, 7.5, 7, $body);
both(sub { my $s = shift; ell($s * 2.6, 83, -11.5, 1.2, 0.8, 0.6, 'eye') });
box(-3, 79, -12, 3, 79, -11, 'rockDark');
for my $a (-60, -30, 0, 30, 60) {
	my $r = $a * 3.14159 / 180;
	cap([ sin($r) * 6, 88, -5 + cos($r) * -2 ], [ sin($r) * 7.5, 96 - abs($a) / 15, -6 ], 1.6, 0.4, sub { $_[1] > 92 ? 'iceGlow' : 'ice' });
}

# ---- Arms: massive; the club in the right hand.
mirror(sub {
	part(side('UpperArm'), 'Torso', [ $S * 16, 68, 0 ], 'Shoulder');
	ell($S * 17, 70, 0, 7, 6, 7, $fur);
	cap([ $S * 16, 68, 0 ], [ $S * 20, 52, -2 ], 6, 5.4, $body);
	part(side('Forearm'), side('UpperArm'), [ $S * 20, 52, -2 ], 'Elbow');
	cap([ $S * 20, 52, -2 ], [ $S * 21, 36, -4 ], 5.4, 5.8, $body);
	ell($S * 21, 33, -4.5, 6, 5.6, 6, 'rockDark');
});
part('Club', 'RightForearm', [ 21, 33, -5 ], 'Club grip');
cap([ 21, 33, -5 ], [ 21, 30, -16 ], 2.2, 2.2, 'wood');
cap([ 21, 30, -16 ], [ 21, 26, -40 ], 5, 8, $body, flat => 1);
for my $t (20, 26, 32, 38) {
	cap([ 21, 28, -$t ], [ 21 + ($t % 2 ? 6 : -6), 30 + $t / 8, -$t - 2 ], 1.4, 0.4, 'iceGlow');
}

# ---- Legs.
mirror(sub {
	part(side('Thigh'), 'Hips', [ $S * 7, 38, 0 ], 'Hip');
	cap([ $S * 7, 38, 0 ], [ $S * 8, 20, 0 ], 7, 6, $body);
	part(side('Shin'), side('Thigh'), [ $S * 8, 20, 0 ], 'Knee');
	cap([ $S * 8, 20, 0 ], [ $S * 8, 5, 1 ], 6, 7, $body);
	box($S * 3, 0, -7, $S * 13, 3, 7, 'rockDark');
});

finish();
