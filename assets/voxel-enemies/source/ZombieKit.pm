package ZombieKit;
# The zombie shared by Zombie, FrozenZombie and Husk (designs/). Same
# geometry and the same colour ORDER in all three, so they share one mesh
# and differ only by palette: the design passes its colours to colours(),
# then calls body(). 0.2 units at unit 2; human-sized (about 40 units).
use strict; use warnings;
use VoxLib;

my $U = 2;

my @ORDER = qw(skin skinDark wound shirt shirtDark trousers trousersDark hair eye socket tooth shoe rib belt);

sub colours {
	my (%c) = @_;
	for my $n (@ORDER) {
		my $v = $c{$n} or die "ZombieKit: no colour $n\n";
		color($n, @$v[ 0 .. 2 ], ($n eq 'eye' ? (glow => 1) : ()));
	}
}

sub body {
	my $skin = sub {
		my ($x, $y, $z) = @_;
		my $n = VoxLib::cellnoise($x, $y, $z, 3, 541);
		return 'wound' if $n < 0.06;
		return 'skinDark' if $n < 0.24;
		return 'skin';
	};
	my $shirt = sub {
		my ($x, $y, $z) = @_;
		return 'shirtDark' if VoxLib::cellnoise($x, $y, $z, 3, 542) < 0.3;
		return 'shirt';
	};
	my $trousers = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 543) < 0.3 ? 'trousersDark' : 'trousers' };

	# ---- Hips: trousers, a rope belt.
	part('Hips', undef, [ 0, 19, 0 ], 'Root: shamble');
	ell(0, 19.2, 0, 4.2, 2.6, 2.8, $trousers);
	cyl('y', 0, 0, 4.3, 20.6, 21.4, 'belt');

	# ---- Legs: torn trouser legs, bare shins, one shoe and one bare foot.
	mirror(sub {
		part(side('Thigh'), 'Hips', [ $S * 2.2, 18, 0 ], 'Hip');
		cap([ $S * 2.2, 18, 0 ], [ $S * 2.4, 9.6, -0.4 ], 1.8, 1.55, $trousers);
		part(side('Shin'), side('Thigh'), [ $S * 2.4, 9.6, -0.4 ], 'Knee');
		cap([ $S * 2.4, 9.6, -0.4 ], [ $S * 2.4, 1.8, 0.2 ], 1.5, 1.25, $trousers);
		painting(sub { cap([ $S * 2.4, 6.4, -0.2 ], [ $S * 2.4, 1.6, 0.2 ], 1.6, 1.4, $skin) }) if $S > 0;	# torn short
		ell($S * 2.4, 0.9, -0.9, 1.5, 0.95, 2.4, $S > 0 ? 'skinDark' : 'shoe');
	});

	# ---- Torso: a torn shirt over a gaunt chest, ribs showing through a rip.
	part('Torso', 'Hips', [ 0, 21, 0 ], 'Waist: lurch');
	cap([ 0, 21, 0 ], [ 0, 29.4, 0.4 ], 3.6, 4.2, $shirt);
	ell(0, 29.6, 0.4, 5.4, 2.2, 3.1, $shirt);
	painting(sub {
		ell(1.6, 25.4, -3.6, 1.9, 2.4, 1.2, 'skinDark');				# the rip
		for my $r (0 .. 2) { box(0.4, 24.2 + $r * 1.0, -4.6, 2.8, 24.5 + $r * 1.0, -3, 'rib') }
		ell(-2.2, 23, 3.4, 1.4, 1.6, 1.0, $skin);					# a hole at the back
	});
	for my $f (-2 .. 2) { cap([ $f * 1.6, 21.4, -3.2 ], [ $f * 1.7, 19.4 - abs($f) * 0.3, -3.4 ], 0.5, 0.35, 'shirtDark') }	# ragged hem

	# ---- Head: lolling, a slack jaw, dark sockets with pale glowing eyes, lank hair.
	part('Head', 'Torso', [ 0, 31.2, -0.4 ], 'Neck: loll');
	cap([ 0, 31.2, -0.2 ], [ 0, 32.6, -0.4 ], 1.4, 1.4, $skin);			# neck
	ell(0, 35.4, -0.4, 3.2, 3.4, 3.2, $skin);
	cap([ -2.6, 36.4, -3.0 ], [ 2.6, 36.4, -3.0 ], 0.6, 0.6, 'skinDark');	# brow
	both(sub {
		my $s = shift;
		ell($s * 1.3, 35.6, -2.8, 0.95, 0.8, 0.6, 'socket');
		ell($s * 1.3, 35.6, -3.15, 0.45, 0.4, 0.3, 'eye');
	});
	ell(0, 34.6, -3.4, 0.6, 0.8, 0.5, 'skinDark');					# nose stump
	painting(sub { ell(0, 37.6, 0.2, 3.5, 1.6, 3.5, 'hair') });
	for my $h ([ -2.4, 1.2 ], [ 2.0, 1.8 ], [ -0.4, 2.8 ], [ 2.8, -0.4 ]) {
		chain([ [ $h->[0], 37, $h->[1] ], [ $h->[0] * 1.15, 34.6, $h->[1] * 1.2 + 0.4 ] ], [ 0.6, 0.35 ], 'hair');
	}
	part('Jaw', 'Head', [ 0, 33.6, -1.2 ], 'Jaw: groan');
	ell(0, 32.6, -1.8, 2.4, 1.2, 2.1, $skin);
	painting(sub { box(-1.6, 33.1, -4.2, 1.6, 33.7, -3.2, 'tooth') });
	painting(sub { box(-1.4, 32.6, -4.2, 1.4, 33.0, -3.2, 'socket') });

	# ---- Arms: thin, the sleeves ripped off at the elbow, long hands.
	mirror(sub {
		part(side('UpperArm'), 'Torso', [ $S * 4.6, 29.4, 0.4 ], 'Shoulder');
		cap([ $S * 4.6, 29.4, 0.4 ], [ $S * 5.2, 23.4, 0 ], 1.45, 1.25, $shirt);
		part(side('Forearm'), side('UpperArm'), [ $S * 5.2, 23.4, 0 ], 'Elbow');
		cap([ $S * 5.2, 23.4, 0 ], [ $S * 5.4, 17.4, -0.8 ], 1.15, 1.0, $skin);
		ell($S * 5.5, 16.2, -1.0, 1.1, 1.4, 1.1, 'skinDark');
		for my $f (-1, 0, 1) { cap([ $S * (5.5 + $f * 0.5), 15.4, -1.2 ], [ $S * (5.6 + $f * 0.6), 13.8, -1.4 ], 0.35, 0.3, 'skinDark') }
	});
}

1;
