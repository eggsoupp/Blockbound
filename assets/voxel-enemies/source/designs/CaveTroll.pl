# Cave Troll: a huge, hunched troll of the deep caves. Grey-green warty
# hide, a small head with a heavy underbite and tusks, long arms that hang
# to the ground, a hide loincloth, and a spiked log club. A rare giant.
use strict; use warnings;
use VoxLib;

model('CaveTroll', voxel => 0.2, desc => 'Huge hunched cave troll with warty hide, tusks, long arms and a spiked log club');

color(skin => 112, 126, 98);
color(skinDark => 80, 92, 70);
color(wart => 140, 150, 110);
color(hide => 98, 72, 50);
color(club => 112, 82, 58);
color(clubDark => 80, 58, 40);
color(spike => 170, 170, 176);
color(eye => 255, 202, 82, glow => 1);
color(tusk => 232, 222, 192);

my $skin = sub {
	my ($x, $y, $z) = @_;
	return 'wart' if VoxLib::noise($x, $y, $z, 351) < 0.05;
	return VoxLib::cellnoise($x, $y, $z, 3, 352) < 0.35 ? 'skinDark' : 'skin';
};

part('Body', undef, [ 0, 34, 0 ], 'Root body: lumber');
ell(0, 34, 2, 14, 12, 11, $skin);	# gut
ell(0, 48, 4, 16, 12, 12, $skin);	# hunched shoulders
prism('x', [ [ -10, 30 ], [ 10, 30 ], [ 8, 18 ], [ -8, 18 ] ], -12, 12, 'hide');
ell(0, 53, -6, 6.5, 5, 6, $skin);	# thick neck

part('Head', 'Body', [ 0, 54, -8 ], 'Neck: roar');
ell(0, 58, -13, 6, 5.6, 6, $skin);
both(sub {
	my $s = shift;
	ell($s * 2.4, 60, -18.5, 1, 0.8, 0.6, 'eye');
	cap([ $s * 2.8, 64, -14 ], [ $s * 6, 67, -11 ], 1.4, 0.4, $skin);	# ears
});
part('Jaw', 'Head', [ 0, 55, -12 ], 'Jaw: roar');
ell(0, 54, -16, 5.4, 2.6, 4, 'skinDark');
both(sub { my $s = shift; cap([ $s * 3, 55, -19 ], [ $s * 3.5, 60, -20 ], 0.9, 0.3, 'tusk') });

mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 15, 50, 0 ], 'Shoulder');
	cap([ $S * 15, 50, 0 ], [ $S * 19, 32, -2 ], 5.4, 4.6, $skin);
	part(side('Forearm'), side('UpperArm'), [ $S * 19, 32, -2 ], 'Elbow');
	cap([ $S * 19, 32, -2 ], [ $S * 20, 14, -4 ], 4.6, 5, $skin);
	ell($S * 20, 11, -4.5, 5.4, 4.4, 5.4, 'skinDark');

	part(side('Thigh'), 'Body', [ $S * 7, 26, 2 ], 'Hip');
	cap([ $S * 7, 26, 2 ], [ $S * 8, 13, 0 ], 5.4, 4.6, $skin);
	part(side('Shin'), side('Thigh'), [ $S * 8, 13, 0 ], 'Knee');
	cap([ $S * 8, 13, 0 ], [ $S * 8, 3, 1 ], 4.4, 5, $skin);
	box($S * 4, 0, -6, $S * 12, 2, 5, 'skinDark');
});

part('Club', 'RightForearm', [ 20, 11, -5 ], 'Club grip');
cap([ 20, 11, -5 ], [ 20, 11, -12 ], 2, 2, 'clubDark');
cap([ 20, 11, -12 ], [ 20, 13, -34 ], 3.6, 6, sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 353) < 0.4 ? 'clubDark' : 'club' }, flat => 1);
for my $t (18, 23, 28, 32) {
	my $a = $t * 1.7;
	cap([ 20 + sin($a) * 4, 12 + cos($a) * 4, -$t ], [ 20 + sin($a) * 7.5, 12 + cos($a) * 7.5, -$t ], 0.9, 0.3, 'spike');
}

finish();
