# Thornback Boar: a stocky Plains boar with bristly brown hide, a ridge
# of bramble thorns down its back, and curved ivory tusks. It minds its own
# business until something hits it.
use strict; use warnings;
use VoxLib;

model('ThornbackBoar', voxel => 0.2, desc => 'Stocky bristly boar with a ridge of bramble thorns and curved tusks');

color(hide => 112, 76, 50);
color(hideDark => 76, 50, 34);
color(snout => 210, 150, 140);
color(tusk => 240, 232, 210);
color(thorn => 72, 110, 50);
color(thornTip => 200, 190, 140);
color(hoof => 50, 40, 34);
color(eye => 24, 18, 16);

my $hide = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 181) < 0.35 ? 'hideDark' : 'hide' };

part('Body', undef, [ 0, 14, 0 ], 'Root body: trot, charge');
ell(0, 15, -2, 7.5, 7, 11, $hide);
ell(0, 14, 7, 6.5, 6, 6, $hide);
for my $z (-10, -6, -2, 2, 6, 10) {
	cap([ 0, 21, $z ], [ 0, 25 - abs($z) / 6, $z + 2 ], 1.3, 0.3, sub { $_[1] > 23 ? 'thornTip' : 'thorn' });
}

part('Head', 'Body', [ 0, 15, -11 ], 'Head: gore');
ell(0, 14, -15, 5, 5, 5.5, $hide);
cap([ 0, 13, -18 ], [ 0, 11.5, -22 ], 3.2, 2.6, $hide);
ell(0, 11.5, -22.5, 2.4, 2, 1, 'snout');
both(sub {
	my $s = shift;
	box($s * 3, 16, -18, $s * 3, 16, -18, 'eye');
	chain([ [ $s * 2.4, 10.5, -21 ], [ $s * 3.6, 12, -23 ], [ $s * 3.4, 15, -23.5 ] ], [ 0.7, 0.6, 0.3 ], 'tusk');
	cap([ $s * 3, 18.5, -13 ], [ $s * 4.5, 21, -12 ], 1.2, 0.4, $hide);	# ears
});

mirror(sub {
	for my $l ([ 'Fore', -8 ], [ 'Hind', 8 ]) {
		my ($n, $z) = @$l;
		part(side($n . 'leg'), 'Body', [ $S * 4, 10, $z ], "$n leg");
		cap([ $S * 4, 10, $z ], [ $S * 4.2, 2, $z ], 2.2, 1.6, $hide);
		box($S * 3, 0, $z - 1.5, $S * 5.5, 1.5, $z + 1, 'hoof');
	}
});

part('Tail', 'Body', [ 0, 16, 13 ], 'Tail flick');
chain([ [ 0, 16, 13 ], [ 0, 15, 15 ], [ 0, 13, 15.5 ] ], [ 0.5, 0.4, 0.3 ], 'hideDark');

finish();
