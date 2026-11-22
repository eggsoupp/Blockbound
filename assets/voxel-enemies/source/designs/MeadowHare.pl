# Meadow Hare: a brown hare of the Plains with long black-tipped ears, a
# white belly and cotton tail, and big hind feet. Passive and shy.
use strict; use warnings;
use VoxLib;

model('MeadowHare', voxel => 0.2, desc => 'Brown meadow hare with long black-tipped ears, a white belly and a cotton tail');

color(fur => 156, 116, 76);
color(furDark => 120, 86, 54);
color(belly => 238, 230, 214);
color(earIn => 232, 170, 160);
color(tip => 40, 32, 28);
color(eye => 24, 18, 14);
color(nose => 220, 140, 150);

my $fur = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 4.5 && abs($x) < 2.5;
	return VoxLib::cellnoise($x, $y, $z, 2, 401) < 0.3 ? 'furDark' : 'fur';
};

part('Body', undef, [ 0, 6, 0 ], 'Root: hop');
ell(0, 6, 1, 3.6, 3.6, 5, $fur);
ell(0, 7, 5, 3.8, 3.8, 3.4, $fur);
ell(0, 8, 8.4, 1.6, 1.6, 1.4, 'belly');

part('Head', 'Body', [ 0, 8, -3 ], 'Head: sniff');
ell(0, 9, -5, 2.6, 2.6, 3, $fur);
rbox(0, 8.5, -8, 0, 8.5, -8, 'nose');
both(sub { my $s = shift; rbox($s * 2, 10, -6, $s * 2, 10, -6, 'eye') });
mirror(sub {
	part(side('Ear'), 'Head', [ $S * 1.2, 11, -4 ], 'Ear');
	cap([ $S * 1.2, 11, -4 ], [ $S * 2, 18, -2 ], 1, 0.8, sub { $_[1] > 16.5 ? 'tip' : $_[2] < -3.4 ? 'earIn' : 'fur' });

	part(side('Foreleg'), 'Body', [ $S * 1.6, 4, -3 ], 'Front leg');
	cap([ $S * 1.6, 4, -3 ], [ $S * 1.6, 0.5, -3.5 ], 0.8, 0.7, 'fur');
	part(side('Hindleg'), 'Body', [ $S * 2.6, 5, 4 ], 'Hind leg: kick');
	ell($S * 2.8, 4, 4.5, 1.4, 2.4, 2.4, $fur);
	cap([ $S * 2.8, 1, 5 ], [ $S * 2.8, 0.5, 0 ], 0.9, 0.8, 'furDark');
});

finish();
