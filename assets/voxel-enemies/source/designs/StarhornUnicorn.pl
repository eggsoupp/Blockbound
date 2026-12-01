# Starhorn Unicorn: the Hallow's horse. A white coat, a mane and tail in
# pastel rainbow bands, gilded hooves, and a spiral crystal horn that
# glows. Built on the Gloomrider steed's proportions.
use strict; use warnings;
use VoxLib;

model('StarhornUnicorn', voxel => 0.2, desc => 'Hallow unicorn with a rainbow mane and tail, gilded hooves and a glowing spiral horn');

color(coat => 246, 244, 252);
color(coatShade => 216, 212, 234);
color(hoof => 232, 192, 82);
color(r1 => 255, 154, 204);
color(r2 => 255, 212, 142);
color(r3 => 156, 232, 202);
color(r4 => 152, 192, 255);
color(r5 => 212, 162, 255);
color(horn => 255, 236, 186, glow => 1);
color(hornLine => 220, 170, 255, glow => 1);
color(eye => 70, 90, 170);
color(nose => 222, 186, 206);

my $coat = sub { VoxLib::cellnoise($_[0], $_[1], $_[2], 3, 41) < 0.22 ? 'coatShade' : 'coat' };
my @bands = qw(r1 r2 r3 r4 r5);
my $rainbow = sub { $bands[ int(($_[1] + $_[2]) / 3) % 5 ] };

# ---- Body.
part('Body', undef, [ 0, 30, 0 ], 'Root body: gallop bob');
ell(0, 30, 1, 7.5, 7.5, 15, $coat);
ell(0, 31, -9, 7.8, 8, 7, $coat);
ell(0, 31, 11, 7.6, 7.4, 7, $coat);

# ---- Neck and mane.
part('Neck', 'Body', [ 0, 35, -14 ], 'Neck');
chain([ [ 0, 34, -14 ], [ 0, 44, -20 ], [ 0, 50, -22 ] ], [ 4.6, 3.6, 3.1 ], $coat);
for my $k (0 .. 7) {
	my $y = 36 + $k * 2;
	my $z = -12 - $k * 1.1;
	cap([ 0, $y, $z ], [ 0, $y - 3, $z + 5 ], 1.8, 0.8, $rainbow);
}

# ---- Head: muzzle, eyes, ears, the horn.
part('Head', 'Neck', [ 0, 50, -22 ], 'Head toss');
cap([ 0, 52, -23 ], [ 0, 47, -34 ], 3.6, 2.4, $coat);
ell(0, 47, -34, 2.4, 2, 2, 'nose');
both(sub {
	my $s = shift;
	ell($s * 2.9, 51.5, -27, 0.9, 1, 1, 'eye');
	cap([ $s * 2, 55, -22 ], [ $s * 2.6, 58.5, -21 ], 1, 0.4, $coat);
});
cap([ 0, 54, -27 ], [ 0, 64, -33 ], 1.4, 0.3, sub { ($_[1] + $_[2]) % 3 == 0 ? 'hornLine' : 'horn' });
cap([ 0, 53, -22 ], [ 0, 51, -15 ], 1.6, 0.8, $rainbow);	# forelock to mane

# ---- Legs.
mirror(sub {
	for my $l ([ 'Fore', -12, -13, -12 ], [ 'Hind', 14, 18, 15 ]) {
		my ($n, $z, $zk, $zh) = @$l;
		part(side($n . 'leg'), 'Body', [ $S * 5, 26, $z ], "$n leg: shoulder/hip");
		cap([ $S * 5, 27, $z ], [ $S * 5, 14, $zk ], 2.8, 1.8, $coat);
		part(side($n . 'hoof'), side($n . 'leg'), [ $S * 5, 14, $zk ], "$n leg: knee/hock");
		cap([ $S * 5, 14, $zk ], [ $S * 5, 4, $zh ], 1.7, 1.5, $coat);
		cap([ $S * 5, 7, $zh ], [ $S * 5, 4, $zh ], 2.2, 2.4, $rainbow);	# feathering
		cyl('y', $S * 5, $zh - 0.5, 2.3, 0, 3, 'hoof');
	}
});

# ---- Tail.
part('Tail', 'Body', [ 0, 33, 16 ], 'Tail sway');
chain([ [ 0, 33, 16 ], [ 0, 31, 22 ], [ 0, 24, 27 ], [ 0, 15, 28 ] ], [ 2.2, 3, 2.6, 1 ], $rainbow);

finish();
