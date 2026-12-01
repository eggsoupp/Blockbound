# Rot Grub: a fat, pale Corruption maggot, its segments blotched with
# purple rot, a ring of tiny teeth, and violet glowing pustules on its back.
use strict; use warnings;
use VoxLib;

model('RotGrub', voxel => 0.2, desc => 'Fat pale corruption maggot with rot-blotched segments, a toothed mouth and glowing pustules');

color(flesh => 214, 196, 200);
color(fleshDark => 170, 148, 162);
color(rot => 122, 72, 150);
color(pus => 200, 120, 255, glow => 1);
color(mouth => 60, 20, 50);
color(tooth => 240, 232, 220);

my $flesh = sub {
	my ($x, $y, $z) = @_;
	return 'rot' if VoxLib::cellnoise($x, $y, $z, 2, 431) < 0.22;
	return int($z + 40) % 3 == 0 ? 'fleshDark' : 'flesh';
};

part('Body', undef, [ 0, 3, 0 ], 'Root: inch');
ell(0, 3.4, 0, 3.4, 3.2, 3.4, $flesh);
ell(0, 6, 0, 0.9, 0.9, 0.9, 'pus');
part('Front', 'Body', [ 0, 3, -2.5 ], 'Front: rear up, bite');
ell(0, 3.2, -4.6, 3.2, 3, 2.8, $flesh);
ell(0, 3, -7.2, 2.6, 2.6, 2, $flesh);
cyl('z', 0, 3, 1.8, -9.2, -9, 'mouth');
for my $a (0 .. 5) {
	my $r = $a * 60 * 3.14159 / 180;
	rbox(sin($r) * 1.6, 3 + cos($r) * 1.6, -9.4, sin($r) * 1.6, 3 + cos($r) * 1.6, -9.4, 'tooth');
}
ell(1.6, 5.6, -4.4, 0.8, 0.8, 0.8, 'pus');
part('Back', 'Body', [ 0, 3, 2.5 ], 'Back: inch');
ell(0, 3, 4.8, 3, 2.8, 2.8, $flesh);
ell(0, 2.6, 7.6, 2.2, 2, 2.2, $flesh);
ell(-1.4, 5.2, 5, 0.8, 0.8, 0.8, 'pus');

finish();
