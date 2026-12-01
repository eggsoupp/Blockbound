# Gorehound: a skinless Crimson hound. Raw red muscle striped with sinew,
# ribs showing on the flanks, a ridge of bone spikes down the spine, a long
# fanged bone skull with burning eyes, and veins that glow like embers.
use strict; use warnings;
use VoxLib;

model('Gorehound', voxel => 0.2, desc => 'Skinless Crimson hound with a bone-spiked spine, a long fanged skull and burning eyes');

color(flesh => 172, 38, 46);
color(fleshDark => 112, 20, 30);
color(sinew => 214, 98, 96);
color(bone => 234, 222, 198);
color(boneDark => 178, 162, 134);
color(gum => 92, 14, 24);
color(eye => 255, 214, 90, glow => 1);
color(vein => 255, 76, 70, glow => 1);

my $hide = sub {
	my ($x, $y, $z) = @_;
	return 'vein' if VoxLib::noise($x, $y, $z, 11) < 0.025;
	return 'sinew' if ($z + 40) % 5 == 0 && $y > 18;
	return VoxLib::cellnoise($x, $y, $z, 2, 4) < 0.25 ? 'fleshDark' : 'flesh';
};

# ---- Body: deep chest, tucked loins, ribs on the flanks, spine spikes.
part('Body', undef, [ 0, 22, 0 ], 'Root body: gait bob, pounce');
ell(0, 23, -7, 7.5, 7.5, 10, $hide);
ell(0, 22, 8, 6, 6, 10, $hide);
cap([ 0, 22, -12 ], [ 0, 21, 14 ], 6, 5, $hide);
masked(sub { abs($_[0]) >= 4 && $_[1] < 27 && $_[1] > 15 }, sub {
	painting(sub { box(-9, 15, $_, 9, 28, $_, 'bone') for (-13, -10, -7, -4) });
});
masked(sub { $_[1] < 17 }, sub { painting(sub { ell(0, 22, 0, 9, 8, 20, 'fleshDark') }) });
for my $z (-16, -12, -8, -4, 0, 4, 8, 12) {
	my $h = 35 - abs($z + 6) / 4;
	cap([ 0, 28, $z ], [ 0, $h, $z + 3 ], 1.5, 0.3, sub { $_[1] > $h - 2 ? 'bone' : 'boneDark' });
}

# ---- Head: neck, bone skull over a red snout, eyes, horned ears, fangs.
part('Head', 'Body', [ 0, 26, -15 ], 'Neck: bite, howl');
cap([ 0, 25, -14 ], [ 0, 28, -21 ], 4.6, 3.8, $hide);
ell(0, 28, -22, 4.5, 4.2, 5, $hide);
cap([ 0, 27, -24 ], [ 0, 26, -33 ], 3.4, 2.4, $hide);
cap([ 0, 30.5, -19 ], [ 0, 28.5, -32 ], 2.9, 1.7, 'bone');
both(sub {
	my $s = shift;
	ell($s * 3.2, 29, -24.5, 1, 1, 1, 'eye');
	cap([ $s * 2.5, 31, -19 ], [ $s * 4.5, 35, -14 ], 1.2, 0.4, 'bone');
	box($s * 2.4, 24, -32, $s * 2.4, 25, -25, 'bone');
	cap([ $s * 2.4, 25, -29 ], [ $s * 2.4, 22.5, -29.5 ], 0.6, 0.3, 'bone');
});

# ---- Jaw: drops for the bite and the howl.
part('Jaw', 'Head', [ 0, 25, -21 ], 'Jaw: bite');
cap([ 0, 24, -22 ], [ 0, 23.5, -32 ], 2.8, 2, 'fleshDark');
box(-1, 25, -31, 1, 25, -23, 'gum');
both(sub {
	my $s = shift;
	box($s * 2.2, 25, -31, $s * 2.2, 26, -24, 'bone');
	cap([ $s * 2, 25, -27 ], [ $s * 2, 27.5, -27.5 ], 0.6, 0.3, 'bone');
});

# ---- Legs: muscled upper legs, bony lower legs, clawed paws.
mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 5, 20, -11 ], 'Front leg: shoulder');
	cap([ $S * 5, 21, -11 ], [ $S * 5.5, 10, -12 ], 2.8, 2, $hide);
	ell($S * 5.5, 10, -12, 2, 2, 2, 'fleshDark');
	part(side('Forepaw'), side('Foreleg'), [ $S * 5.5, 10, -12 ], 'Front leg: elbow');
	cap([ $S * 5.5, 10, -12 ], [ $S * 5.5, 2, -13 ], 1.8, 1.6, $hide);
	ell($S * 5.5, 1.5, -14, 2.2, 1.5, 3, 'fleshDark');
	cap([ $S * 5.5 + $_, 1, -16 ], [ $S * 5.5 + $_, 0, -18.5 ], 0.6, 0.3, 'bone') for (-1, 0, 1);

	part(side('Hindleg'), 'Body', [ $S * 5, 21, 11 ], 'Hind leg: hip');
	ell($S * 5, 18, 12, 3, 5, 4, $hide);
	cap([ $S * 5, 19, 12 ], [ $S * 5.5, 9, 16 ], 2.6, 1.8, $hide);
	part(side('Hindpaw'), side('Hindleg'), [ $S * 5.5, 9, 16 ], 'Hind leg: hock');
	cap([ $S * 5.5, 9, 16 ], [ $S * 5.5, 2, 13 ], 1.6, 1.5, $hide);
	ell($S * 5.5, 1.5, 12, 2, 1.5, 2.6, 'fleshDark');
	cap([ $S * 5.5 + $_, 1, 10 ], [ $S * 5.5 + $_, 0, 8 ], 0.6, 0.3, 'bone') for (-1, 1);
});

# ---- Tail: a whip of muscle with bone barbs.
part('Tail', 'Body', [ 0, 24, 17 ], 'Tail lash');
chain([ [ 0, 24, 17 ], [ 0, 26, 23 ], [ 0, 24, 29 ], [ 0, 21, 33 ] ], [ 2, 1.6, 1.1, 0.6 ], $hide);
cap([ 0, 26.5, 21 + $_ * 4 ], [ 0, 28.5 - $_, 23 + $_ * 4 ], 0.7, 0.3, 'bone') for (0, 1, 2);

finish();
