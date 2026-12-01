# Bile Toad: a bloated purple toad of the Corruption, warted all over, its
# throat sac glowing with the bile it spits. The tongue lies inside the
# mouth at rest and shoots out on the lash (pz offset).
use strict; use warnings;
use VoxLib;

model('BileToad', voxel => 0.2, desc => 'Bloated warty Corruption toad with a glowing bile sac and a long tongue');

color(skin => 112, 70, 152);
color(skinDark => 72, 40, 106);
color(belly => 178, 190, 96);
color(wart => 150, 204, 64);
color(bile => 176, 255, 70, glow => 1);
color(mouth => 58, 18, 40);
color(tongue => 214, 90, 150);
color(eye => 255, 222, 70, glow => 1);
color(pupil => 20, 10, 20);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'wart' if VoxLib::noise($x, $y, $z, 23) < 0.06;
	return 'belly' if $y < 8;
	return VoxLib::cellnoise($x, $y, $z, 3, 6) < 0.3 ? 'skinDark' : 'skin';
};

# ---- Body: a fat, low dome.
part('Body', undef, [ 0, 12, 0 ], 'Root body: breathe, hop');
ell(0, 12, 3, 11, 9, 12, $skin);
ell(0, 16, 8, 8, 6, 8, $skin);

# ---- Head: wide and flat, bulging eyes on top, the tongue inside.
part('Head', 'Body', [ 0, 15, -8 ], 'Head: spit');
ell(0, 15, -12, 10, 5.5, 8, $skin);
both(sub {
	my $s = shift;
	ell($s * 6, 20, -12, 2.7, 2.7, 2.7, 'eye');
	box($s * 6, 20, -15, $s * 6, 21, -14.5, 'pupil');
});
box(-8, 13, -20, 8, 13, -17, 'mouth');	# lip line

part('Tongue', 'Head', [ 0, 12, -10 ], 'Tongue: shoots out');
cap([ 0, 12, -10 ], [ 0, 12, -17 ], 1.5, 1.6, 'tongue');
ell(0, 12, -17, 2, 1.6, 2, 'tongue');

# ---- Jaw: the lower jaw and the glowing bile sac under it.
part('Jaw', 'Head', [ 0, 12, -8 ], 'Jaw: gape');
ell(0, 10, -13, 9, 3.2, 7, 'belly');
box(-8, 12, -19, 8, 12, -17, 'mouth');
ell(0, 7.5, -12, 6, 3.6, 5, 'bile');

# ---- Legs: stubby front legs, folded fat hind legs with webbed feet.
mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 7, 9, -8 ], 'Front leg');
	cap([ $S * 7, 9, -8 ], [ $S * 9, 2, -12 ], 2, 1.6, $skin);
	ell($S * 9.5, 0.6, -13, 2.6, 0.8, 2.6, 'skinDark');

	part(side('Thigh'), 'Body', [ $S * 8, 11, 8 ], 'Hip: hop');
	ell($S * 9, 9, 9, 3.6, 4.5, 6, $skin);
	part(side('Foot'), side('Thigh'), [ $S * 10, 5, 4 ], 'Hind foot: push');
	cap([ $S * 10, 5, 4 ], [ $S * 11, 1, -1 ], 1.8, 1.4, $skin);
	box($S * 9, 0, -5, $S * 13, 0, 0, 'skinDark');
});

finish();
