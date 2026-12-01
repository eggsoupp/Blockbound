# Pixie: a tiny Hallow fairy in a petal dress, with lavender hair, butterfly
# wings of stained-glass colours and a glowing wand. Day, Hallow.
use strict; use warnings;
use VoxLib;

model('Pixie', voxel => 0.2, desc => 'Tiny Hallow fairy in a petal dress with stained-glass wings and a glowing wand');

color(skin => 250, 222, 206);
color(hair => 196, 160, 255);
color(dress => 255, 150, 210);
color(dressLight => 255, 196, 232);
color(wingA => 140, 220, 255, glow => 1);
color(wingB => 255, 180, 240, glow => 1);
color(wingEdge => 250, 250, 255);
color(eye => 60, 40, 120);
color(wand => 240, 220, 150);
color(star => 255, 250, 180, glow => 1);

part('Body', undef, [ 0, 16, 0 ], 'Root: flit');
cap([ 0, 18, 0 ], [ 0, 15, 0 ], 1.2, 1.4, 'dress');
for my $a (0, 72, 144, 216, 288) {
	my $r = $a * 3.14159 / 180;
	cap([ 0, 15, 0 ], [ sin($r) * 3, 12.5, cos($r) * 3 ], 1.4, 0.6, $a % 144 ? 'dress' : 'dressLight');
}
both(sub { my $s = shift; cap([ $s * 0.6, 13, 0 ], [ $s * 0.7, 9.5, 0.4 ], 0.5, 0.4, 'skin') });

part('Head', 'Body', [ 0, 19, 0 ], 'Head');
ell(0, 21, 0, 2, 2, 2, 'skin');
masked(sub { $_[2] > -1.4 || $_[1] > 22 }, sub { ell(0, 21.6, 0.3, 2.5, 2.4, 2.4, 'hair') });
cap([ 0, 22, 1.5 ], [ 0, 19, 3.6 ], 1, 0.6, 'hair');
both(sub { my $s = shift; rbox($s * 0.8, 21, -2, $s * 0.8, 21, -2, 'eye') });

mirror(sub {
	part(side('Wing'), 'Body', [ $S * 0.8, 18, 1 ], 'Wing: flutter');
	prism('z', [ [ $S * 0.8, 18 ], [ $S * 5, 24 ], [ $S * 7, 22 ], [ $S * 5, 17 ] ], 2, 2, sub { $_[0] * $S > 4.6 || $_[1] > 23 ? 'wingEdge' : 'wingA' });
	prism('z', [ [ $S * 0.8, 17 ], [ $S * 5, 15 ], [ $S * 5.5, 12 ], [ $S * 2.5, 13 ] ], 2, 2, 'wingB');
	part(side('Arm'), 'Body', [ $S * 1.4, 18, 0 ], 'Arm: cast');
	cap([ $S * 1.4, 18, 0 ], [ $S * 2.4, 15, -0.6 ], 0.5, 0.45, 'skin');
});
part('Wand', 'RightArm', [ 2.4, 15, -0.6 ], 'Wand');
cap([ 2.4, 14, -0.6 ], [ 2.4, 18, -1.5 ], 0.35, 0.35, 'wand');
ell(2.4, 18.8, -1.7, 1, 1, 1, 'star');

finish();
