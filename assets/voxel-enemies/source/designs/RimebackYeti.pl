# Rimeback Yeti: a shaggy white ape of the Tundra with a blue-grey face,
# curled horns, huge clawed hands and a back grown over with ice crystals.
use strict; use warnings;
use VoxLib;

model('RimebackYeti', voxel => 0.2, desc => 'Shaggy Tundra yeti with curled horns, huge clawed hands and ice crystals on its back');

color(fur => 236, 241, 248);
color(furShade => 200, 212, 230);
color(furDeep => 158, 176, 204);
color(skin => 96, 114, 146);
color(skinDark => 66, 80, 108);
color(horn => 212, 202, 178);
color(ice => 168, 222, 255);
color(iceGlow => 200, 246, 255, glow => 1);
color(eye => 120, 232, 255, glow => 1);
color(mouth => 36, 26, 46);
color(tooth => 246, 244, 236);

my $fur = sub {
	my ($x, $y, $z) = @_;
	my $n = VoxLib::cellnoise($x, $y, $z, 2, 13);
	return $n < 0.07 ? 'furDeep' : $n < 0.32 ? 'furShade' : 'fur';
};
sub crystal { my ($a, $b, $r) = @_; cap($a, $b, $r, 0.4, sub { $_[1] > $b->[1] - 2 ? 'iceGlow' : 'ice' }) }

# ---- Body: belly, barrel chest, a hump grown over with ice.
part('Body', undef, [ 0, 26, 0 ], 'Root body');
ell(0, 28, 0, 10, 10, 8, $fur);
ell(0, 38, -1, 12, 9, 9, $fur);
ell(0, 42, 4, 11, 8, 8, $fur);
crystal([ -4, 46, 6 ], [ -6, 54, 9 ], 2.2);
crystal([ 1, 47, 7 ], [ 1, 56, 10 ], 2.6);
crystal([ 5, 45, 6 ], [ 8, 52, 10 ], 2);
crystal([ -2, 42, 10 ], [ -3, 47, 15 ], 1.6);
crystal([ 4, 40, 10 ], [ 5, 44, 14 ], 1.4);
for my $p ([ -9, 32, -7 ], [ 9, 32, -7 ], [ -6, 22, -6 ], [ 6, 22, -6 ]) {
	cap([ @$p ], [ $p->[0] * 1.1, $p->[1] - 3, $p->[2] - 1 ], 1.4, 0.5, $fur);	# shaggy tufts
}

# ---- Head: fur hood, bare blue face, glowing eyes, curled horns.
part('Head', 'Body', [ 0, 47, -5 ], 'Neck: roar');
ell(0, 50, -6, 6, 6, 6, $fur);
masked(sub { $_[2] < -8 }, sub { ell(0, 49, -9, 4.5, 4.4, 3, 'skin') });
box(-4, 52, -12, 4, 52, -10, 'furShade');	# brow
both(sub {
	my $s = shift;
	ell($s * 2, 50.5, -11.5, 0.9, 0.9, 0.8, 'eye');
	chain([ [ $s * 4.5, 53, -5 ], [ $s * 8, 56, -4 ], [ $s * 9.5, 54, -8 ], [ $s * 8, 51, -9 ] ], [ 1.6, 1.3, 1, 0.5 ], 'horn');
});
box(-2, 48, -12, 2, 48, -11, 'skinDark');	# nose

part('Jaw', 'Head', [ 0, 46, -8 ], 'Jaw: roar');
cap([ 0, 46, -8 ], [ 0, 44.5, -11 ], 3.4, 3, 'skin');
box(-2, 46, -12, 2, 46, -11, 'mouth');
both(sub { my $s = shift; cap([ $s * 1.8, 46, -12 ], [ $s * 2, 48, -12 ], 0.6, 0.3, 'tooth') });

# ---- Arms: long, shaggy, hands like shovels.
mirror(sub {
	part(side('UpperArm'), 'Body', [ $S * 11, 44, 0 ], 'Shoulder');
	ell($S * 11, 44, 0, 5, 5, 5, $fur);
	cap([ $S * 11, 44, 0 ], [ $S * 14, 32, -1 ], 4.2, 3.8, $fur);

	part(side('Forearm'), side('UpperArm'), [ $S * 14, 32, -1 ], 'Elbow');
	cap([ $S * 14, 32, -1 ], [ $S * 14, 19, -3 ], 3.8, 3.4, $fur);
	ell($S * 14, 15, -4, 4.2, 4, 4.4, 'skin');
	cap([ $S * (12.5 + $_ * 1.5), 12, -7 ], [ $S * (12.5 + $_ * 1.5), 10, -10 ], 0.8, 0.3, 'horn') for (0, 1, 2);
});

# ---- Legs.
mirror(sub {
	part(side('Thigh'), 'Body', [ $S * 6, 24, 2 ], 'Hip');
	cap([ $S * 6, 24, 2 ], [ $S * 6.5, 12, 0 ], 4.6, 4, $fur);
	part(side('Shin'), side('Thigh'), [ $S * 6.5, 12, 0 ], 'Knee');
	cap([ $S * 6.5, 12, 0 ], [ $S * 6.5, 3, 1 ], 3.6, 3.8, $fur);
	box($S * 3.5, 0, -4, $S * 9.5, 2, 4, 'skinDark');
	cap([ $S * (4 + $_ * 2.5), 1, -4 ], [ $S * (4 + $_ * 2.5), 0.5, -6 ], 0.7, 0.3, 'horn') for (0, 1, 2);
});

finish();
