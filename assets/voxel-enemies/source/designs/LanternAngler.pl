# Lantern Angler: a deep-cave angler that crawled out of the water and
# never went back. A round dark body on two stubby legs, a huge underbite
# full of needle teeth, tiny pale eyes, and a glowing lure on a stalk.
use strict; use warnings;
use VoxLib;

model('LanternAngler', voxel => 0.2, desc => 'Cave angler on stubby legs with a needle-toothed underbite and a glowing lure');

color(skin => 58, 64, 78);
color(skinDark => 36, 40, 52);
color(belly => 112, 116, 120);
color(fin => 84, 96, 120);
color(lure => 255, 248, 170, glow => 1);
color(lureCore => 255, 255, 230, glow => 1);
color(tooth => 236, 232, 220);
color(eye => 220, 232, 240);
color(mouth => 30, 12, 20);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 7;
	return VoxLib::cellnoise($x, $y, $z, 2, 161) < 0.3 ? 'skinDark' : 'skin';
};

part('Body', undef, [ 0, 11, 0 ], 'Root: waddle');
ell(0, 12, 0, 8, 8, 8.5, $skin);
both(sub {
	my $s = shift;
	ell($s * 4, 16, -6.5, 1, 1, 0.8, 'eye');
	prism('z', [ [ $s * 7, 13 ], [ $s * 11, 15 ], [ $s * 10, 10 ] ], 0, 1, 'fin');	# side fins
});
prism('x', [ [ 7, 14 ], [ 13, 17 ], [ 14, 11 ], [ 8, 9 ] ], 0, 0, 'fin');	# tail fin stub

# ---- Jaw: the underbite, with needle teeth.
part('Jaw', 'Body', [ 0, 9, -4 ], 'Jaw: gape, bite');
ell(0, 8, -8, 6.5, 3, 4, $skin);
box(-5, 10, -11, 5, 10, -8, 'mouth');
for my $x (-5 .. 5) {
	next if $x % 2;
	cap([ $x, 10, -11.5 ], [ $x, 13, -12 ], 0.4, 0.2, 'tooth');
}

# ---- Lure: a stalk from the forehead to a glowing bulb.
part('Lure', 'Body', [ 0, 19, -3 ], 'Lure: bob, flash');
chain([ [ 0, 19, -3 ], [ 0, 24, -5 ], [ 0, 25, -9 ], [ 0, 22, -12 ] ], [ 0.7, 0.6, 0.5, 0.4 ], 'fin');
ell(0, 21, -12.5, 1.8, 1.8, 1.8, 'lure');
ell(0, 21, -13.5, 0.8, 0.8, 0.8, 'lureCore');

mirror(sub {
	part(side('Leg'), 'Body', [ $S * 3.5, 5, 0 ], 'Leg');
	cap([ $S * 3.5, 5, 0 ], [ $S * 4, 1, -0.5 ], 2, 1.8, 'skinDark');
	ell($S * 4, 0.6, -1.5, 2.2, 0.8, 2.8, 'skinDark');
});

finish();
