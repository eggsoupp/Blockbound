# Penguin: a round tundra penguin, black back and white front, an orange
# beak and feet, yellow cheek patches and stubby flippers. Passive; waddles
# in groups.
use strict; use warnings;
use VoxLib;

model('Penguin', voxel => 0.2, desc => 'Round tundra penguin with a white front, yellow cheeks and stubby flippers');

color(black => 34, 38, 50);
color(white => 240, 242, 246);
color(cheek => 252, 210, 70);
color(beak => 240, 140, 40);
color(eye => 12, 12, 16);

my $coat = sub { $_[2] < -1.6 && abs($_[0]) < 3.6 ? 'white' : 'black' };

part('Body', undef, [ 0, 6, 0 ], 'Root: waddle');
ell(0, 7, 0, 4.4, 6, 4, $coat);
part('Head', 'Body', [ 0, 12, 0 ], 'Head');
ell(0, 14, -0.4, 3.2, 3, 3, sub { $_[2] < -2 && $_[1] < 14 ? 'white' : 'black' });
both(sub {
	my $s = shift;
	rbox($s * 2.2, 14, -2.6, $s * 2.8, 13, -2, 'cheek');
	rbox($s * 1.2, 15, -3.2, $s * 1.2, 15, -3.2, 'eye');
});
cap([ 0, 14, -3 ], [ 0, 13.5, -5.4 ], 0.9, 0.4, 'beak');

mirror(sub {
	part(side('Flipper'), 'Body', [ $S * 4, 10, 0 ], 'Flipper: flap');
	cap([ $S * 4, 10, 0 ], [ $S * 5.6, 4, 0.6 ], 1.2, 0.6, 'black');
	part(side('Foot'), 'Body', [ $S * 1.8, 1.4, -1 ], 'Foot: waddle');
	rbox($S * 0.8, 0, -3.2, $S * 2.8, 0.6, -0.2, 'beak');
});

finish();
