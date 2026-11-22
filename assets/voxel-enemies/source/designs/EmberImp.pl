# Ember Imp: a small horned imp of the Magma Depths. Red skin, a pale
# belly, black horns, bat wings, a grin, burning eyes and a tail that ends
# in a flame.
use strict; use warnings;
use VoxLib;

model('EmberImp', voxel => 0.2, desc => 'Small horned red imp with bat wings, burning eyes and a flame-tipped tail');

color(skin => 198, 52, 42);
color(skinDark => 132, 28, 28);
color(belly => 232, 124, 82);
color(horn => 54, 36, 36);
color(wing => 110, 30, 30);
color(membrane => 172, 62, 42);
color(eye => 255, 232, 80, glow => 1);
color(flame => 255, 152, 40, glow => 1);
color(mouth => 40, 10, 10);
color(tooth => 246, 236, 210);

my $skin = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 91) < 0.22 ? 'skinDark' : 'skin' };

# ---- Body.
part('Body', undef, [ 0, 12, 0 ], 'Root: hop');
ell(0, 13, 0, 4.4, 5, 3.6, $skin);
masked(sub { $_[2] < -2 }, sub { ell(0, 12.5, 0, 4.5, 4, 3.8, 'belly') });

# ---- Head: big for the body, horns, a wide grin.
part('Head', 'Body', [ 0, 18, -0.5 ], 'Neck');
ell(0, 21, -0.5, 4, 4, 3.8, $skin);
both(sub {
	my $s = shift;
	chain([ [ $s * 2.5, 24, 0 ], [ $s * 4, 27, 1 ], [ $s * 3.5, 29.5, 2.5 ] ], [ 1, 0.7, 0.3 ], 'horn');
	ell($s * 1.6, 21.5, -4, 0.8, 0.8, 0.6, 'eye');
	cap([ $s * 3.6, 21, -0.5 ], [ $s * 6, 22.5, 0.5 ], 0.8, 0.3, $skin);	# pointed ears
});
box(-2, 19, -4.2, 2, 19, -3.8, 'mouth');
box($_, 19, -4.4, $_, 19, -4.4, 'tooth') for (-1, 1);

# ---- Arms and legs.
mirror(sub {
	part(side('Arm'), 'Body', [ $S * 4.5, 16, 0 ], 'Shoulder: throw');
	cap([ $S * 4.5, 16, 0 ], [ $S * 6.5, 11, -1.5 ], 1.2, 1, $skin);
	ell($S * 6.6, 10.5, -1.8, 1.2, 1.2, 1.2, 'skinDark');
	part(side('Leg'), 'Body', [ $S * 2, 9, 0 ], 'Hip');
	chain([ [ $S * 2, 9, 0 ], [ $S * 2.5, 5, -1.5 ], [ $S * 2.5, 1, 0.5 ] ], [ 1.5, 1.2, 1 ], $skin);
	box($S * 1.5, 0, -1.5, $S * 3.5, 0.5, 1, 'horn');

	# ---- Wings: membrane between bony fingers.
	part(side('Wing'), 'Body', [ $S * 2.5, 16, 2.5 ], 'Wing flap');
	prism('z', [ [ $S * 2.5, 16 ], [ $S * 11, 22 ], [ $S * 12.5, 14 ], [ $S * 9, 11 ], [ $S * 6, 13 ] ], 2.5, 3, 'membrane');
	chain([ [ $S * 2.5, 16, 2.7 ], [ $S * 11, 22, 2.7 ], [ $S * 12.5, 14, 2.7 ] ], [ 0.6, 0.5, 0.3 ], 'wing');
});

# ---- Tail, with its flame.
part('Tail', 'Body', [ 0, 9, 3 ], 'Tail swish');
chain([ [ 0, 9, 3 ], [ 0, 6, 7 ], [ 0, 7, 11 ] ], [ 0.8, 0.6, 0.5 ], $skin);
cap([ 0, 7, 11 ], [ 0, 10, 13 ], 1.4, 0.4, 'flame');

finish();
