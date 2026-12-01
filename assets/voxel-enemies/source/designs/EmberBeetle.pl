# Ember Beetle: a Magma Depths bombardier beetle with a black basalt shell
# split by glowing lava seams, a stubby horn, and a hot vent at its rear
# that sprays burning spray.
use strict; use warnings;
use VoxLib;

model('EmberBeetle', voxel => 0.2, desc => 'Basalt-shelled bombardier beetle split by glowing lava seams, with a hot rear vent');

color(basalt => 46, 40, 40);
color(basaltLight => 74, 64, 60);
color(lava => 255, 120, 30, glow => 1);
color(lavaHot => 255, 210, 90, glow => 1);
color(leg => 36, 30, 30);
color(eye => 255, 160, 60, glow => 1);

my $shell = sub {
	my ($x, $y, $z) = @_;
	return 'lava' if abs($x) < 0.6 && $y > 6;
	return 'lava' if VoxLib::cellnoise($x, $y, $z, 2, 461) < 0.08;
	return VoxLib::cellnoise($x, $y, $z, 2, 462) < 0.35 ? 'basaltLight' : 'basalt';
};

part('Body', undef, [ 0, 4, 0 ], 'Root: scuttle');
ell(0, 4.6, 0.6, 4.4, 3.6, 5.6, $shell);
cyl('z', 0, 4, 1.4, 6, 6.6, 'lavaHot');	# the vent
part('Head', 'Body', [ 0, 4, -4.4 ], 'Head: butt');
ell(0, 4, -6, 2.8, 2.2, 2, 'basalt');
cap([ 0, 5, -7.2 ], [ 0, 7.4, -9 ], 1, 0.4, 'basaltLight');
both(sub { my $s = shift; rbox($s * 1.8, 4.6, -7.6, $s * 1.8, 4.6, -7.6, 'eye') });

mirror(sub {
	for my $k (0 .. 2) {
		my $z = -3 + $k * 3;
		part(side("Leg$k"), 'Body', [ $S * 3.4, 3, $z ], "Leg $k");
		chain([ [ $S * 3.4, 3, $z ], [ $S * 6, 4, $z + ($k - 1) ], [ $S * 7, 0.5, $z + ($k - 1) * 2 ] ], [ 0.6, 0.5, 0.4 ], 'leg');
	}
});

finish();
