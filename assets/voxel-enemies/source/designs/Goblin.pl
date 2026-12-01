# Goblin: small, wiry and mean, roaming the Plains in packs. A big head
# thrust forward on a hunched back, broad drooping ears (their own parts, so
# they flop), a long hooked nose, slit-pupilled yellow eyes and a toothy
# grin; a pot belly under a leather harness, a hide loincloth, bowed legs on
# big flat feet, and a rusty cleaver. Modelled at 0.1-stud voxels (unit 2):
# coordinates below are in 0.2 units.
use strict; use warnings;
use VoxLib;
use GoblinKit;

my $U = 2;
model('Goblin', voxel => 0.1, unit => $U, desc => 'Wiry green goblin with floppy ears, a hooked nose, a leather harness and a rusty cleaver');

color(skin => 116, 166, 70);
color(skinDark => 84, 128, 52);
color(skinLight => 150, 194, 96);
color(earIn => 200, 136, 108);
color(eye => 255, 214, 60, glow => 1);
color(pupil => 30, 20, 10);
color(mouth => 50, 24, 22);
color(tooth => 238, 228, 198);
color(leather => 132, 88, 52);
color(leatherDark => 94, 62, 38);
color(strap => 70, 44, 28);
color(buckle => 200, 172, 92);
color(nail => 58, 46, 34);
color(hair => 46, 36, 30);
color(iron => 156, 156, 162);
color(ironDark => 112, 112, 120);
color(rust => 146, 92, 56);
color(wood => 106, 74, 46);

GoblinKit::body();

# ---- The cleaver: wooden grip in the right fist, a broad notched blade forward.
part('Cleaver', 'RightForearm', [ 5.6, 8.4, -1.4 ], 'Weapon grip');
cap([ 5.6, 8.4, 0.6 ], [ 5.6, 8.4, -3.2 ], 0.55, 0.55, 'wood');
prism('x', [ [ -3.2, 9.4 ], [ -8.2, 9.9 ], [ -8.6, 6.8 ], [ -3.6, 6.4 ] ], 5.3, 5.9,
	sub { $_[1] <= 6.9 * $U ? 'iron' : $_[1] >= 9.6 * $U ? 'ironDark' : (VoxLib::cellnoise(@_[0 .. 2], 2, 503) < 0.35 ? 'rust' : 'iron') });
cutting(sub { box(5.2, 6.4, -6.6, 6, 6.9, -6.1) });		# a notch in the edge

finish();
