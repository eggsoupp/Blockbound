# Scarecrow: what walks the Plains fields at night. A carved pumpkin head
# with a candle-lit face under a floppy hat, a patched coat stuffed with
# straw that pokes out at the cuffs, a rope belt, and a rusty sickle.
use strict; use warnings;
use VoxLib;

model('Scarecrow', voxel => 0.2, desc => 'Night-walking scarecrow with a candle-lit pumpkin head, a patched straw coat and a rusty sickle');

color(pumpkin => 236, 128, 32);
color(pumpkinDark => 184, 88, 20);
color(stem => 90, 110, 40);
color(glow => 255, 220, 90, glow => 1);
color(hat => 84, 64, 44);
color(hatBand => 140, 40, 36);
color(coat => 92, 108, 72);
color(coatPatch => 150, 120, 80);
color(straw => 232, 200, 96);
color(rope => 170, 140, 90);
color(post => 104, 76, 50);
color(blade => 150, 146, 140);
color(rust => 140, 80, 50);

my $coat = sub {
	my ($x, $y, $z) = @_;
	return 'coatPatch' if VoxLib::cellnoise($x, $y, $z, 3, 171) < 0.12;
	return 'rope' if $y == 21;
	return 'coat';
};
my $straw = sub { VoxLib::noise($_[0], $_[1], $_[2], 172) < 0.5 ? 'straw' : 'rope' };

# ---- Hips: the coat tail over straw legs.
part('Hips', undef, [ 0, 20, 0 ], 'Root: lurch');
cap([ 0, 22, 0 ], [ 0, 15, 0 ], 4.4, 5.5, $coat, flat => 1);
for my $a (0 .. 11) {
	my $r = $a * 30 * 3.14159 / 180;
	cap([ sin($r) * 4.5, 15, cos($r) * 4.5 ], [ sin($r) * 5, 12 - $a % 3, cos($r) * 5 ], 0.5, 0.3, 'straw');
}

mirror(sub {
	part(side('Leg'), 'Hips', [ $S * 2, 16, 0 ], 'Leg: stiff stride');
	cap([ $S * 2, 16, 0 ], [ $S * 2.4, 2, 0 ], 1.6, 1.3, $straw);
	box($S * 1, 0, -2, $S * 3.5, 1.5, 1.5, 'post');
});

# ---- Torso: the coat, shoulders, rope belt.
part('Torso', 'Hips', [ 0, 22, 0 ], 'Waist');
cap([ 0, 22, 0 ], [ 0, 32, 0 ], 4.6, 5.4, $coat);
ell(0, 32, 0, 7, 2.4, 4.6, $coat);

# ---- Head: the pumpkin, its face, the hat.
part('Head', 'Torso', [ 0, 34, 0 ], 'Neck: loll');
ell(0, 38, 0, 5, 4.4, 5, sub { abs($_[0]) % 3 == 0 ? 'pumpkinDark' : 'pumpkin' });
cutting(sub {
	both(sub { my $s = shift; box($s * 1, 39, -5, $s * 3, 40, -3) });
	box(-3, 36, -5, 3, 36, -3);
	box(-2, 35, -5, -2, 35, -3);
	box(2, 35, -5, 2, 35, -3);
});
ell(0, 37.5, -1, 3, 2.6, 3, 'glow');
cyl('y', 0, 0, 7.5, 42, 42, 'hat');
cyl('y', 0, 0, 4.4, 43, 43, 'hatBand');
cap([ 0, 43, 0 ], [ 0.5, 48, 1.5 ], 4, 1.4, 'hat');

# ---- Arms: stiff sleeves with straw cuffs; the sickle in the right hand.
mirror(sub {
	part(side('Arm'), 'Torso', [ $S * 6, 31, 0 ], 'Shoulder');
	cap([ $S * 6, 31, 0 ], [ $S * 12, 26, -1 ], 1.8, 1.6, $coat);
	cap([ $S * 12, 26, -1 ], [ $S * 14, 24, -1.5 ], 1.2, 0.6, 'straw');
});
part('Sickle', 'RightArm', [ 13.5, 24.5, -1.5 ], 'Sickle grip');
cap([ 13.5, 21, -1.5 ], [ 13.5, 28, -1.5 ], 0.6, 0.6, 'post');
chain([ [ 13.5, 28, -1.5 ], [ 13.5, 31, -4 ], [ 13.5, 30, -8 ], [ 13.5, 27, -10 ] ], [ 0.7, 0.8, 0.6, 0.3 ], sub { $_[2] < -6 ? 'blade' : 'rust' });

finish();
