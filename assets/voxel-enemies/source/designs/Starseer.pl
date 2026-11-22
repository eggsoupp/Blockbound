# Starseer: the rare watcher of Starfall Hollow. A hovering figure in a
# robe of night sky, its head a single great starry eye inside a ring of
# light, with two long sleeved arms whose open hands hold small stars.
use strict; use warnings;
use VoxLib;

model('Starseer', voxel => 0.2, desc => 'Hovering night-sky robed watcher whose head is one great starry eye inside a halo');

color(robe => 30, 28, 70);
color(robeDeep => 18, 16, 46);
color(trim => 200, 180, 110);
color(star => 236, 240, 255, glow => 1);
color(halo => 255, 236, 170, glow => 1);
color(iris => 120, 140, 255, glow => 1);
color(pupil => 10, 8, 30);
color(sclera => 230, 234, 255);
color(hand => 140, 150, 210);

my $robe = sub {
	my ($x, $y, $z) = @_;
	return 'star' if VoxLib::noise($x, $y, $z, 251) < 0.035;
	return 'trim' if $y == 9 || $y == 10;
	return VoxLib::cellnoise($x, $y, $z, 3, 252) < 0.35 ? 'robeDeep' : 'robe';
};

# ---- Robe: floating, hem frayed into points; nothing under it.
part('Robe', undef, [ 0, 24, 0 ], 'Root: hover');
cap([ 0, 36, 0 ], [ 0, 9, 0 ], 5, 9, $robe, flat => 1);
cutting(sub {
	ell(0, 16, 0, 7, 8, 7);
	for my $a (0 .. 15) {
		my $r = $a * 22.5 * 3.14159 / 180;
		box(sin($r) * 7, 9, cos($r) * 7, sin($r) * 9.5, 9 + ($a % 2) * 3, cos($r) * 9.5);
	}
});
ell(0, 36, 0, 8, 2.6, 5.5, $robe);	# shoulders

# ---- Eye: the head, inside a halo.
part('Eye', 'Robe', [ 0, 39, 0 ], 'Eye: look, beam');
ell(0, 43, 0, 4.4, 4.4, 4.4, 'sclera');
ell(0, 43, -3, 2.6, 2.6, 1.6, 'iris');
ell(0, 43, -4.2, 1.1, 1.1, 0.5, 'pupil');
cyl('z', 0, 43, 7, 1, 1, 'halo', inner => 6);
for my $a (0, 72, 144, 216, 288) {
	my $r = $a * 3.14159 / 180;
	ell(sin($r) * 6.5, 43 + cos($r) * 6.5, 1, 0.8, 0.8, 0.8, 'star');
}

# ---- Arms: long sleeves, glowing hands each holding a star.
mirror(sub {
	part(side('UpperArm'), 'Robe', [ $S * 7, 35, 0 ], 'Shoulder');
	cap([ $S * 7, 35, 0 ], [ $S * 10, 27, -2 ], 1.8, 2.4, $robe);
	part(side('Forearm'), side('UpperArm'), [ $S * 10, 27, -2 ], 'Elbow');
	cap([ $S * 10, 27, -2 ], [ $S * 12, 21, -5 ], 2.4, 2.8, $robe);
	ell($S * 12.3, 19.5, -6, 1.2, 1.4, 1.2, 'hand');
	ell($S * 12.3, 18, -7.5, 1.1, 1.1, 1.1, 'star');
});

finish();
