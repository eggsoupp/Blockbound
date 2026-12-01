package GoblinKit;
# The goblin body shared by the Goblin and the Goblin Bomber (designs/),
# drawn in 0.2 units at unit 2. The design declares the colours first:
# skin skinDark skinLight earIn eye pupil mouth tooth leather leatherDark
# strap buckle nail. body() draws Hips, legs, Torso, Head, ears and arms;
# the design adds the gear. Hands are at (+-5.6, 8.4, -1.4).
use strict; use warnings;
use VoxLib;

my $U = 2;

sub body {
	my $skin = sub {
		my ($x, $y, $z) = @_;
		return 'skinDark' if VoxLib::cellnoise($x, $y, $z, 3, 501) < 0.14;
		return 'skin';
	};
	my $hide = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 2, 502) < 0.3 ? 'leatherDark' : 'leather' };

	# ---- Hips: a hide loincloth, ragged flaps front and back, belt and pouch.
	part('Hips', undef, [ 0, 11, 0.4 ], 'Root: scurry');
	ell(0, 11, 0.4, 3.4, 2.3, 2.6, $hide);
	prism('x', [ [ -2.4, 10 ], [ -2.9, 10 ], [ -3.1, 5.6 ], [ -2.2, 6.2 ] ], -2, 2, $hide);	# front flap
	prism('x', [ [ 2.6, 10 ], [ 3.1, 10 ], [ 3.4, 6 ], [ 2.6, 6.4 ] ], -2.4, 2.4, $hide);	# back flap
	cyl('y', 0, 0.4, 3.55, 11.8, 12.6, 'strap');			# belt
	rbox(-0.8, 11.6, -3.4, 0.8, 12.8, -3.0, 'buckle');
	ell(2.9, 10.6, -1.6, 1.0, 1.2, 0.9, 'leatherDark');		# pouch

	# ---- Legs: short, bowed out at the knee, big flat three-toed feet.
	mirror(sub {
		part(side('Thigh'), 'Hips', [ $S * 2.1, 10, 0.4 ], 'Hip');
		cap([ $S * 2.1, 10, 0.4 ], [ $S * 3, 5.6, -0.4 ], 1.45, 1.2, $skin);
		part(side('Shin'), side('Thigh'), [ $S * 3, 5.6, -0.4 ], 'Knee');
		ell($S * 3, 5.6, -0.6, 1.3, 1.2, 1.3, 'skinDark');		# knobbly knee
		cap([ $S * 3, 5.6, -0.4 ], [ $S * 2.7, 1.8, 0.4 ], 1.15, 0.95, $skin);
		ell($S * 2.7, 0.9, -1.1, 1.7, 0.95, 2.6, 'skinDark');	# foot
		for my $t (-1, 0, 1) {
			cap([ $S * 2.7 + $t * 1, 0.6, -2.8 ], [ $S * 2.7 + $t * 1.15, 0.45, -3.9 ], 0.55, 0.45, 'skinDark');
			rbox($S * 2.7 + $t * 1.15, 0, -4.2, $S * 2.7 + $t * 1.15, 0.5, -4.2, 'nail');
		}
	});

	# ---- Torso: hunched forward, a pot belly, a harness across the chest.
	part('Torso', 'Hips', [ 0, 12.6, 0.4 ], 'Waist: hunch');
	cap([ 0, 12.6, 0.6 ], [ 0, 17.6, 1.6 ], 3.0, 3.4, $skin);
	ell(0, 14.2, -0.9, 2.7, 2.7, 2.4, 'skinLight');			# belly
	ell(0, 17.8, 1.3, 3.9, 1.8, 2.7, $skin);				# shoulders
	ell(0, 17.6, 2.8, 2.6, 1.6, 1.4, 'skinDark');			# hunch
	painting(sub {
		cap([ -3.4, 18.8, -1.6 ], [ 3.2, 12.6, -2.6 ], 0.7, 0.7, 'strap');
		cap([ -3.4, 18.8, 3.4 ], [ 3.2, 12.6, 3.0 ], 0.7, 0.7, 'strap');
	});
	ell(0.1, 15.6, -2.7, 0.7, 0.7, 0.4, 'buckle');

	# ---- Head: big and thrust forward; long hooked nose, slit-eyed, grinning.
	part('Head', 'Torso', [ 0, 18.8, -0.4 ], 'Neck: twitch');
	ell(0, 22, -1.6, 3.7, 3.3, 3.3, $skin);				# skull
	ell(0, 20.2, -2.6, 3.1, 1.9, 2.5, $skin);				# jaw and jowls
	cap([ -2.9, 23.6, -4.2 ], [ 2.9, 23.6, -4.2 ], 0.8, 0.8, 'skinDark');	# brow ridge
	chain([ [ 0, 23, -4.4 ], [ 0, 22.1, -6.3 ], [ 0, 20.8, -6.8 ] ], [ 1.05, 0.8, 0.55 ], 'skin');	# nose
	painting(sub { chain([ [ 0, 23.6, -4.6 ], [ 0, 22.8, -6.2 ] ], [ 0.5, 0.4 ], 'skinLight') });
	rbox(-0.3, 20.6, -7.2, 0.3, 21, -6.9, 'skinDark');
	both(sub {
		my $s = shift;
		ell($s * 1.65, 22.6, -4.2, 1.05, 0.85, 0.55, 'eye');
		box($s * 1.65, 22.1, -4.8, $s * 1.65, 23.1, -4.6, 'pupil');	# slit
		ell($s * 2.9, 21.2, -3.3, 0.9, 0.7, 0.7, 'skinLight');		# cheek
	});
	painting(sub {
		box(-2.4, 19.5, -6, 2.4, 20.3, -4.0, 'mouth');				# the grin, carved in the jowls
		for my $t (-2, -1, 0, 1, 2) { box($t * 0.95 - 0.2, 20.05, -6, $t * 0.95 + 0.2, 20.3, -4.0, 'tooth') }
	});
	both(sub { my $s = shift; box($s * 1.95 - 0.2, 19.4, -5.3, $s * 1.95 + 0.2, 20.9, -5.0, 'tooth') });	# fangs up
	painting(sub { ell(0, 25.2, 0, 2.2, 0.8, 2.4, 'skinDark') });		# a darker crown

	mirror(sub {
		part(side('Ear'), 'Head', [ $S * 3.2, 22.6, -1.0 ], 'Ear: flop');
		# A broad flat leaf, swept out and a little back and down.
		masked(sub { my ($x, $y, $z) = @_; my $t = (abs($x) / $U - 3.2) / 5.6; abs($z / $U - (-1.0 + 1.8 * $t)) <= 0.55 }, sub {
			cap([ $S * 3.2, 22.6, -1.0 ], [ $S * 8.8, 22.0, 0.8 ], 1.7, 0.35, 'skin');
			cap([ $S * 3.4, 23.2, -1.0 ], [ $S * 7.4, 23.6, 0.4 ], 1.0, 0.3, 'skin');
		});
		painting(sub {
			masked(sub { my ($x, $y, $z) = @_; my $t = (abs($x) / $U - 3.2) / 5.6; $z / $U <= -1.0 + 1.8 * $t - 0.1 }, sub {
				cap([ $S * 3.6, 22.7, -1.0 ], [ $S * 7.6, 22.4, 0.4 ], 0.9, 0.25, 'earIn');
			});
		});
	});

	# ---- Arms: long, skinny, knobbly elbows, leather bracers, big three-fingered hands.
	mirror(sub {
		part(side('UpperArm'), 'Torso', [ $S * 3.7, 17.6, 1 ], 'Shoulder');
		cap([ $S * 3.7, 17.6, 1 ], [ $S * 5.1, 13.4, 0.3 ], 1.3, 1.0, $skin);
		part(side('Forearm'), side('UpperArm'), [ $S * 5.1, 13.4, 0.3 ], 'Elbow');
		ell($S * 5.1, 13.4, 0.5, 1.05, 1.05, 1.05, 'skinDark');
		cap([ $S * 5.1, 13.4, 0.3 ], [ $S * 5.5, 9.4, -1 ], 1.0, 1.05, $skin);
		cyl('y', $S * 5.4, -0.7, 1.15, 9.6, 11.2, 'leatherDark');	# bracer
		ell($S * 5.6, 8.4, -1.4, 1.3, 1.2, 1.3, 'skinDark');		# hand
		for my $f (-1, 0, 1) {
			cap([ $S * (5.6 + $f * 0.7), 7.6, -2.2 ], [ $S * (5.7 + $f * 0.8), 6.9, -2.6 ], 0.45, 0.35, 'skinDark');
		}
	});

}

1;
