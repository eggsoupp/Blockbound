# Bog Frog: a squat, warty swamp frog with a pale throat sac, bulging
# orange eyes and folded hind legs. Lakes; out more in the rain.
use strict; use warnings;
use VoxLib;

model('BogFrog', voxel => 0.2, desc => 'Squat warty swamp frog with bulging orange eyes and a pale throat sac');

color(skin => 92, 132, 60);
color(skinDark => 60, 96, 42);
color(wart => 132, 162, 72);
color(belly => 222, 214, 152);
color(throat => 240, 228, 170);
color(eye => 250, 150, 40);
color(pupil => 20, 16, 12);
color(mouth => 70, 30, 30);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 3;
	return 'wart' if VoxLib::noise($x, $y, $z, 421) < 0.08;
	return VoxLib::cellnoise($x, $y, $z, 2, 422) < 0.35 ? 'skinDark' : 'skin';
};

part('Body', undef, [ 0, 5, 0 ], 'Root: hop');
ell(0, 5, 0.5, 5, 4, 5.4, $skin);
part('Throat', 'Body', [ 0, 4, -4 ], 'Throat sac: croak');
ell(0, 3.4, -4.6, 3.2, 2, 2.2, 'throat');

part('Head', 'Body', [ 0, 6, -3 ], 'Head: tongue');
ell(0, 7, -5, 4.6, 2.6, 3.4, $skin);
rbox(-3.6, 5.6, -8, 3.6, 5.6, -7, 'mouth');
both(sub {
	my $s = shift;
	ell($s * 2.8, 9.6, -5, 1.6, 1.6, 1.6, 'eye');
	rbox($s * 2.8, 9.6, -6.6, $s * 2.8, 9.6, -6.6, 'pupil');
});

mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 3.4, 3, -3 ], 'Front leg');
	cap([ $S * 3.4, 3, -3 ], [ $S * 4.4, 0.5, -5 ], 0.9, 0.8, $skin);
	ell($S * 4.6, 0.4, -5.8, 1.4, 0.4, 1.2, 'skinDark');
	part(side('Hindleg'), 'Body', [ $S * 4, 4, 3 ], 'Hind leg: hop');
	ell($S * 5, 3.6, 3.4, 1.8, 2.2, 3, $skin);
	cap([ $S * 5.6, 1, 5.5 ], [ $S * 6, 0.5, 0.5 ], 1, 0.8, $skin);
	ell($S * 6.4, 0.4, -0.4, 1.8, 0.4, 1.6, 'skinDark');
});

finish();
