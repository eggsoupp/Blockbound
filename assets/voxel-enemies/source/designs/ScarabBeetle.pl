# Scarab Beetle: a golden desert scarab the size of a dog, its domed shell
# marked with a blue gem, with a toothed head plate and six legs.
use strict; use warnings;
use VoxLib;

model('ScarabBeetle', voxel => 0.2, desc => 'Dog-sized golden scarab with a gem-marked shell and a toothed head plate');

color(gold => 226, 176, 60);
color(goldDark => 168, 120, 34);
color(goldShine => 255, 236, 150);
color(gem => 60, 150, 255, glow => 1);
color(body => 60, 44, 24);
color(leg => 90, 66, 34);
color(eye => 20, 16, 12);

my $gold = sub {
	my ($x, $y, $z) = @_;
	return 'goldShine' if $y > 12 && abs($x) <= 1;
	return VoxLib::cellnoise($x, $y, $z, 3, 201) < 0.3 ? 'goldDark' : 'gold';
};

part('Body', undef, [ 0, 7, 0 ], 'Root: scuttle, roll');
ell(0, 6.5, 1, 6, 4, 8, 'body');
masked(sub { $_[1] >= 7 }, sub { ell(0, 7, 2, 7.5, 6.5, 9, $gold) });
ell(0, 12, 1, 1.6, 1.4, 2, 'gem');

part('Head', 'Body', [ 0, 7, -7 ], 'Head: pinch');
ell(0, 7, -9.5, 4.4, 3.2, 3, $gold);
for my $x (-3 .. 3) {
	cap([ $x, 8, -12 ], [ $x * 1.1, 9, -13.5 ], 0.6, 0.3, 'goldDark') unless $x % 2;
}
both(sub { my $s = shift; box($s * 3, 8, -11, $s * 3, 8, -11, 'eye') });

mirror(sub {
	for my $k (1 .. 3) {
		my $z = -5 + ($k - 1) * 5;
		part(side("Leg$k"), 'Body', [ $S * 4.5, 5, $z ], "Leg $k");
		chain([ [ $S * 4.5, 5, $z ], [ $S * 8, 6, $z + ($k - 2) ], [ $S * 9.5, 0.5, $z + ($k - 2) * 2 ] ], [ 0.8, 0.7, 0.5 ], 'leg');
	}
});

finish();
