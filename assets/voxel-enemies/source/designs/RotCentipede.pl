# Rot Centipede: a long Corruption centipede. Plated purple segments with
# a pair of sickly legs each, a pincered head lifted off the ground, two
# whip antennae and a tail of curved spines. Each segment is a rig part
# so a wave can run down it.
use strict; use warnings;
use VoxLib;

model('RotCentipede', voxel => 0.2, desc => 'Long plated purple centipede with sickly legs, pincers and whip antennae');

color(plate => 104, 60, 140);
color(plateDark => 66, 36, 96);
color(belly => 176, 186, 104);
color(leg => 200, 196, 120);
color(pincer => 236, 224, 170);
color(eye => 180, 255, 90, glow => 1);
color(ooze => 170, 255, 70, glow => 1);

my $plate = sub {
	my ($x, $y, $z) = @_;
	return 'belly' if $y < 3.5;
	return 'ooze' if VoxLib::noise($x, $y, $z, 241) < 0.025;
	return (($z + 80) % 6 < 1) ? 'plateDark' : 'plate';
};
sub legs {
	my ($z) = @_;
	both(sub {
		my $s = shift;
		chain([ [ $s * 3.5, 4, $z ], [ $s * 7, 6, $z - 1 ], [ $s * 8.5, 0.5, $z - 2 ] ], [ 0.7, 0.6, 0.4 ], 'leg');
	});
}

# ---- Head: raised off the ground, pincers, antennae.
part('Body', undef, [ 0, 5, 0 ], 'Root: crawl');
chain([ [ 0, 5, -6 ], [ 0, 5, 6 ] ], [ 4.4, 4.4 ], $plate);
legs($_) for (-4, 2);

part('Neck', 'Body', [ 0, 6, -6 ], 'Neck: rear, strike');
chain([ [ 0, 6, -6 ], [ 0, 9, -11 ] ], [ 4, 3.6 ], $plate);
legs(-9);

part('Head', 'Neck', [ 0, 9, -11 ], 'Head: bite');
ell(0, 10, -14, 3.8, 3, 3.6, 'plateDark');
both(sub {
	my $s = shift;
	ell($s * 2, 11.5, -16.5, 0.7, 0.7, 0.6, 'eye');
	chain([ [ $s * 2, 8.5, -16 ], [ $s * 3.5, 8, -19 ], [ $s * 1.5, 8, -21 ] ], [ 0.8, 0.6, 0.3 ], 'pincer');
	chain([ [ $s * 1.5, 12.5, -16 ], [ $s * 4, 16, -19 ], [ $s * 6, 17, -24 ] ], [ 0.4, 0.3, 0.2 ], 'leg');
});

# ---- Segments behind, each its own part for the wave.
my @segs = ([ 'Seg1', 6, 'Body' ], [ 'Seg2', 18, 'Seg1' ], [ 'Seg3', 30, 'Seg2' ]);
for my $s (@segs) {
	my ($name, $z, $parent) = @$s;
	part($name, $parent, [ 0, 5, $z ], 'Body: wave');
	chain([ [ 0, 5, $z ], [ 0, 4.8, $z + 12 ] ], [ 4.4 - ($z - 6) / 24, 4.1 - ($z - 6) / 24 ], $plate);
	legs($z + 3);
	legs($z + 9);
}
part('Tail', 'Seg3', [ 0, 4.8, 42 ], 'Tail');
chain([ [ 0, 4.8, 42 ], [ 0, 4.5, 48 ] ], [ 3, 2 ], $plate);
both(sub { my $s = shift; chain([ [ $s * 1.5, 5, 48 ], [ $s * 3, 7, 53 ], [ $s * 2, 8, 56 ] ], [ 0.6, 0.4, 0.2 ], 'pincer') });

finish();
