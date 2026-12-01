# Seraph: a winged knight of the Hallow. White-and-gold plate over a long
# armoured skirt that ends above the ground (it hovers), a visored helm
# with a burning slit and a halo, two great white wings in two parts each,
# and a long holy spear. A rare giant.
use strict; use warnings;
use VoxLib;

model('Seraph', voxel => 0.2, desc => 'Hovering winged knight in white-and-gold plate with a halo, great wings and a holy spear');

color(armor => 238, 232, 214);
color(armorShade => 200, 194, 180);
color(gold => 238, 196, 84);
color(cloth => 120, 168, 255);
color(wing => 252, 250, 244);
color(wingShade => 218, 214, 232);
color(glow => 255, 244, 196, glow => 1);
color(halo => 255, 236, 160, glow => 1);
color(shaft => 200, 170, 110);

my $plate = sub {
	my ($x, $y, $z) = @_;
	return 'gold' if ($y + 60) % 8 == 0;
	return VoxLib::cellnoise($x, $y, $z, 3, 331) < 0.3 ? 'armorShade' : 'armor';
};
my $wing = sub { (($_[1] + 40) % 5 == 0) ? 'wingShade' : 'wing' };

# ---- Body: breastplate and the long skirt; nothing below the hem.
part('Body', undef, [ 0, 48, 0 ], 'Root: hover');
cap([ 0, 50, 0 ], [ 0, 66, -1 ], 8, 10, $plate);
cap([ 0, 50, 0 ], [ 0, 18, 0 ], 8, 12, sub { $_[2] < -6 && abs($_[0]) < 3 ? 'cloth' : $plate->(@_) }, flat => 1);
cutting(sub { ell(0, 26, 0, 10, 10, 10) });
ell(0, 60, -10, 2.4, 2.4, 1, 'glow');	# a sunburst on the breastplate

# ---- Head: visored helm, plume, halo.
part('Head', 'Body', [ 0, 68, -1 ], 'Neck');
ell(0, 73, -1, 5, 5.6, 5, $plate);
box(-3, 73, -6, 3, 73, -6, 'glow');
cap([ 0, 78, 0 ], [ 0, 82, 6 ], 1.6, 0.6, 'cloth');
cyl('y', 0, 0, 8, 82, 82, 'halo', inner => 6.8);

# ---- Wings: two parts each, feathered.
mirror(sub {
	part(side('Wing'), 'Body', [ $S * 5, 62, 6 ], 'Wing: beat');
	prism('z', [ [ $S * 5, 64 ], [ $S * 18, 76 ], [ $S * 26, 74 ], [ $S * 20, 58 ], [ $S * 6, 54 ] ], 6, 8, $wing);
	part(side('WingTip'), side('Wing'), [ $S * 24, 72, 7 ], 'Wing tip');
	prism('z', [ [ $S * 22, 76 ], [ $S * 36, 82 ], [ $S * 38, 72 ], [ $S * 30, 60 ], [ $S * 21, 62 ] ], 6.5, 7.5, $wing);
	for my $k (0 .. 3) {
		cap([ $S * (22 + $k * 4), 64 - $k, 7 ], [ $S * (25 + $k * 5), 54 - $k * 2, 7 ], 2.4, 1.2, $k % 2 ? "wingShade" : "wing");	# overlapping flight feathers
	}

	part(side('UpperArm'), 'Body', [ $S * 10, 63, 0 ], 'Shoulder');
	ell($S * 10.5, 64, 0, 4, 3.4, 4, 'gold');
	cap([ $S * 10, 63, 0 ], [ $S * 12, 52, -2 ], 2.6, 2.4, $plate);
	part(side('Forearm'), side('UpperArm'), [ $S * 12, 52, -2 ], 'Elbow');
	cap([ $S * 12, 52, -2 ], [ $S * 12, 42, -5 ], 2.4, 2.8, $plate);
});

# ---- Spear: long, in the right hand, a burning blade.
part('Spear', 'RightForearm', [ 12, 41, -6 ], 'Spear grip');
cap([ 12, 18, -6 ], [ 12, 80, -6 ], 1, 1, 'shaft');
cap([ 12, 80, -6 ], [ 12, 92, -6 ], 2.6, 0.3, 'glow');
box(9, 79, -6, 15, 80, -6, 'gold');

finish();
