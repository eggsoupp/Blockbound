# Astral Stalker: a panther of Starfall Hollow. A coat of deep indigo night
# scattered with glowing stars and joined by faint constellation lines,
# white star eyes, and a long tail that ends in a comet's glow.
use strict; use warnings;
use VoxLib;

model('AstralStalker', voxel => 0.2, desc => 'Starry indigo panther with constellation markings, star eyes and a comet-tipped tail');

color(coat => 34, 30, 74);
color(coatDeep => 20, 18, 48);
color(star => 236, 240, 255, glow => 1);
color(line => 132, 146, 255, glow => 1);
color(eye => 255, 255, 220, glow => 1);
color(claw => 196, 200, 230);

my $coat = sub {
	my ($x, $y, $z) = @_;
	my $n = VoxLib::noise($x, $y, $z, 121);
	return 'star' if $n < 0.03;
	return 'line' if $n < 0.045;
	return VoxLib::cellnoise($x, $y, $z, 3, 122) < 0.35 ? 'coatDeep' : 'coat';
};

part('Body', undef, [ 0, 18, 0 ], 'Root body: stalk, pounce');
ell(0, 19, -6, 6, 6.2, 9, $coat);
ell(0, 18, 7, 5.4, 5.4, 9, $coat);
cap([ 0, 18, -10 ], [ 0, 18, 12 ], 5, 4.6, $coat);

part('Head', 'Body', [ 0, 21, -13 ], 'Neck');
cap([ 0, 20, -13 ], [ 0, 22, -18 ], 4, 3.6, $coat);
ell(0, 22.5, -20, 4.2, 3.8, 4.4, $coat);
cap([ 0, 21.5, -22 ], [ 0, 21, -26 ], 2.8, 2.2, $coat);
both(sub {
	my $s = shift;
	ell($s * 2.4, 24, -23.5, 0.9, 0.7, 0.6, 'eye');
	cap([ $s * 2.6, 25.5, -18 ], [ $s * 3.2, 28.5, -17 ], 1, 0.3, $coat);	# ears
	ell($s * 3.2, 28.6, -17, 0.5, 0.5, 0.5, 'star');
});

part('Jaw', 'Head', [ 0, 20.5, -19 ], 'Jaw');
cap([ 0, 19.8, -20 ], [ 0, 19.5, -25.5 ], 2.4, 1.8, 'coatDeep');
cap([ $_, 20.5, -24.5 ], [ $_, 21.8, -25 ], 0.4, 0.3, 'claw') for (-1.5, 1.5);

mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 4.5, 16, -9 ], 'Front leg: shoulder');
	cap([ $S * 4.5, 17, -9 ], [ $S * 5, 8, -10 ], 2.6, 1.9, $coat);
	part(side('Forepaw'), side('Foreleg'), [ $S * 5, 8, -10 ], 'Front leg: elbow');
	cap([ $S * 5, 8, -10 ], [ $S * 5, 1.5, -11 ], 1.8, 1.7, $coat);
	ell($S * 5, 1, -12, 2.2, 1.2, 2.6, 'coatDeep');
	cap([ $S * (5 + $_), 0.5, -14 ], [ $S * (5 + $_), 0, -15.5 ], 0.4, 0.3, 'claw') for (-1, 0, 1);

	part(side('Hindleg'), 'Body', [ $S * 4.5, 17, 10 ], 'Hind leg: hip');
	ell($S * 4.5, 15, 11, 2.8, 4.6, 3.8, $coat);
	cap([ $S * 4.5, 16, 11 ], [ $S * 5, 8, 14 ], 2.4, 1.7, $coat);
	part(side('Hindpaw'), side('Hindleg'), [ $S * 5, 8, 14 ], 'Hind leg: hock');
	cap([ $S * 5, 8, 14 ], [ $S * 5, 1.5, 12 ], 1.6, 1.5, $coat);
	ell($S * 5, 1, 11, 2, 1.2, 2.4, 'coatDeep');
});

part('Tail', 'Body', [ 0, 20, 16 ], 'Tail: sway');
chain([ [ 0, 20, 16 ], [ 0, 23, 22 ], [ 0, 22, 29 ], [ 0, 25, 34 ] ], [ 1.6, 1.4, 1.1, 0.9 ], $coat);
ell(0, 25.5, 35, 1.6, 1.6, 1.8, 'star');
cap([ 0, 25.5, 35 ], [ 0, 24, 39 ], 1.4, 0.3, 'line');

finish();
