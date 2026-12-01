package SkeletonKit;
# The skeleton shared by SkeletonArcher and SkeletonWarrior (designs/): a
# hollow ribcage (ribs with gaps, a spine and a breastbone), a pelvis, knobbed
# joints, a skull with glowing points in its sockets and its own jaw. The
# design declares: bone boneDark socket eye. 0.2 units at unit 2, about 40
# units tall. Hands at (+-5.1, 16.4, -0.8).
use strict; use warnings;
use VoxLib;

my $U = 2;

sub body {
	my $bone = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 551) < 0.2 ? 'boneDark' : 'bone' };

	# ---- Hips: the pelvis and the base of the spine.
	part('Hips', undef, [ 0, 19, 0 ], 'Root: rattle');
	ell(0, 19.4, 0.2, 2.6, 1.3, 1.7, $bone);
	both(sub { my $s = shift; cap([ $s * 0.8, 20.2, 0.6 ], [ $s * 3, 21.2, 0 ], 0.9, 0.7, $bone) });	# iliac wings
	cap([ 0, 19.6, 0.8 ], [ 0, 21.4, 1.0 ], 0.7, 0.7, $bone);

	mirror(sub {
		part(side('Thigh'), 'Hips', [ $S * 2, 18.4, 0 ], 'Hip');
		ell($S * 2, 18.4, 0, 0.9, 0.9, 0.9, $bone);
		cap([ $S * 2, 18.4, 0 ], [ $S * 2.2, 10.2, -0.2 ], 0.7, 0.6, $bone);
		part(side('Shin'), side('Thigh'), [ $S * 2.2, 10.2, -0.2 ], 'Knee');
		ell($S * 2.2, 10.2, -0.3, 1.0, 1.0, 1.0, 'boneDark');
		cap([ $S * 2.2, 10.2, -0.2 ], [ $S * 2.2, 2.0, 0.2 ], 0.65, 0.55, $bone);
		ell($S * 2.2, 1.6, 0.2, 0.8, 0.8, 0.8, 'boneDark');
		for my $t (-1, 0, 1) { cap([ $S * 2.2 + $t * 0.6, 0.6, -0.2 ], [ $S * 2.2 + $t * 0.75, 0.5, -2.6 ], 0.45, 0.35, $bone) }
		cap([ $S * 2.2, 0.8, 0.4 ], [ $S * 2.2, 0.6, 1.2 ], 0.5, 0.4, $bone);	# heel
	});

	# ---- Torso: the spine, a hollow ribcage, the collarbones.
	part('Torso', 'Hips', [ 0, 21.4, 0.8 ], 'Spine: sway');
	masked(sub {
		my ($x, $y, $z) = @_;
		my ($dx, $dy) = (abs($x) / $U, $y / $U);
		return 1 if $dx < 0.5;							# breastbone and spine
		return ((($dy - 23.4) / 1.5) - int(($dy - 23.4) / 1.5)) < 0.5;	# ribs and gaps
	}, sub {
		ell(0, 27, 0.2, 3.8, 4.0, 2.9, $bone);
	});
	cutting(sub { ell(0, 27, 0.2, 3.0, 3.4, 2.1) });
	cutting(sub { box(-4, 22, -4, 4, 23.4, 4) });					# open below the last rib
	cap([ 0, 21.4, 1.0 ], [ 0, 31, 1.2 ], 0.75, 0.75, $bone);				# the spine, inside the cage
	both(sub {
		my $s = shift;
		cap([ $s * 0.4, 30.8, -1.0 ], [ $s * 4.0, 30.6, 0.4 ], 0.55, 0.55, $bone);	# collarbone
		ell($s * 4.2, 30.4, 0.4, 1.0, 1.0, 1.0, $bone);					# shoulder blade end
	});

	# ---- Head: the skull, deep sockets with points of light, a nose hole; the jaw.
	part('Head', 'Torso', [ 0, 31.8, 0.6 ], 'Neck: rattle');
	cap([ 0, 31.8, 0.8 ], [ 0, 33, 0.4 ], 0.7, 0.7, $bone);
	ell(0, 35.6, -0.2, 2.9, 3.1, 3.0, $bone);
	ell(0, 34, -1.6, 2.3, 1.3, 2.0, $bone);			# cheeks and upper teeth
	both(sub {
		my $s = shift;
		ell($s * 1.15, 35.4, -2.6, 0.95, 0.95, 0.8, 'socket');
		ell($s * 1.15, 35.3, -2.9, 0.35, 0.35, 0.3, 'eye');
	});
	painting(sub { box(-0.35, 33.8, -4, 0.35, 34.4, -2.6, 'socket') });	# nose hole
	painting(sub { for my $t (-2 .. 2) { box($t * 0.7 - 0.15, 33.1, -4, $t * 0.7 + 0.15, 33.4, -2.4, 'boneDark') } });
	part('Jaw', 'Head', [ 0, 33.4, -0.4 ], 'Jaw: chatter');
	ell(0, 32.5, -1.4, 2.1, 0.8, 1.8, $bone);
	painting(sub { for my $t (-2 .. 2) { box($t * 0.7 - 0.15, 32.8, -4, $t * 0.7 + 0.15, 33.3, -2.4, 'boneDark') } });

	# ---- Arms: thin bones, knobbed elbows, bony hands.
	mirror(sub {
		part(side('UpperArm'), 'Torso', [ $S * 4.3, 30, 0.4 ], 'Shoulder');
		cap([ $S * 4.3, 30, 0.4 ], [ $S * 4.8, 23.4, 0 ], 0.65, 0.55, $bone);
		part(side('Forearm'), side('UpperArm'), [ $S * 4.8, 23.4, 0 ], 'Elbow');
		ell($S * 4.8, 23.4, 0, 0.85, 0.85, 0.85, 'boneDark');
		cap([ $S * 4.8, 23.4, 0 ], [ $S * 5.0, 17.4, -0.6 ], 0.55, 0.5, $bone);
		ell($S * 5.1, 16.6, -0.8, 0.9, 0.9, 0.8, $bone);
		for my $f (-1, 0, 1) { cap([ $S * (5.1 + $f * 0.45), 16, -0.9 ], [ $S * (5.2 + $f * 0.5), 14.6, -1.2 ], 0.3, 0.25, $bone) }
	});
}

1;
