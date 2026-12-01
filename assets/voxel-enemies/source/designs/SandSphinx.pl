# Sand Sphinx: a great sandstone sphinx of the Desert. A lion's body
# carved with lines, a pharaoh's face under a striped gold-and-lapis
# headdress, glowing blue eyes, a braided beard, heavy paws and a tufted
# tail. A rare giant.
use strict; use warnings;
use VoxLib;

model('SandSphinx', voxel => 0.2, desc => 'Sandstone sphinx with a lion body, a pharaoh face under a striped headdress and glowing eyes');

color(stone => 216, 186, 130);
color(stoneDark => 172, 142, 92);
color(carve => 148, 118, 78);
color(gold => 232, 186, 72);
color(lapis => 42, 82, 172);
color(eye => 90, 232, 255, glow => 1);
color(mouth => 110, 80, 50);

my $stone = sub {
	my ($x, $y, $z) = @_;
	return 'carve' if ($y + 60) % 7 == 0;
	return VoxLib::cellnoise($x, $y, $z, 3, 311) < 0.3 ? 'stoneDark' : 'stone';
};
my $nemes = sub { (int(($_[1] + 60) / 2) % 2) ? 'gold' : 'lapis' };

# ---- Body: a lion's, lying low in front and high at the haunch.
part('Body', undef, [ 0, 30, 0 ], 'Root body: prowl, pounce');
ell(0, 32, -8, 14, 13, 16, $stone);
ell(0, 33, 14, 13, 12, 14, $stone);
ell(0, 40, -18, 10, 9, 9, $stone);	# chest up to the head

# ---- Head: the face under the headdress, beard below.
part('Head', 'Body', [ 0, 44, -20 ], 'Head: gaze, roar');
ell(0, 54, -28, 8.5, 10, 8, $stone);
masked(sub { $_[2] > -30 || $_[1] > 60 }, sub { ell(0, 56, -26, 11, 12, 10, $nemes) });
prism('z', [ [ -11, 58 ], [ 11, 58 ], [ 13, 40 ], [ -13, 40 ] ], -22, -18, $nemes);	# lappets
both(sub {
	my $s = shift;
	ell($s * 3.4, 56, -35.5, 1.4, 1, 0.8, 'eye');
	rbox($s * 4, 58, -36, $s * 2, 58, -36, 'carve');	# brows
});
rbox(-2, 50, -36, 2, 50, -35, 'mouth');
cyl('y', 0, -33, 2, 40, 47, sub { $_[1] % 2 ? 'gold' : 'lapis' });	# beard
cyl('y', 0, -26, 4.6, 66, 67, 'gold');	# crown band

# ---- Legs: heavy forelegs with big paws, haunches.
mirror(sub {
	part(side('Foreleg'), 'Body', [ $S * 8, 26, -18 ], 'Front leg: shoulder');
	cap([ $S * 8, 28, -18 ], [ $S * 9, 10, -22 ], 6, 4.6, $stone);
	part(side('Forepaw'), side('Foreleg'), [ $S * 9, 10, -22 ], 'Front leg: wrist');
	cap([ $S * 9, 10, -22 ], [ $S * 9, 4, -25 ], 4.4, 4, $stone);
	ell($S * 9, 3, -28, 5, 3, 6, 'stoneDark');
	rbox($S * (6 + $_ * 2.5), 1, -34, $S * (6.6 + $_ * 2.5), 2.5, -33, 'carve') for (0, 1, 2);

	part(side('Hindleg'), 'Body', [ $S * 9, 30, 20 ], 'Hind leg: hip');
	ell($S * 10, 28, 22, 6, 9, 9, $stone);
	cap([ $S * 10, 26, 24 ], [ $S * 10, 12, 28 ], 5, 4, $stone);
	part(side('Hindpaw'), side('Hindleg'), [ $S * 10, 12, 28 ], 'Hind leg: hock');
	cap([ $S * 10, 12, 28 ], [ $S * 10, 4, 24 ], 4, 3.6, $stone);
	ell($S * 10, 3, 21, 4.6, 3, 5, 'stoneDark');
});

# ---- Tail: curling up, with a tuft.
part('Tail', 'Body', [ 0, 36, 27 ], 'Tail sway');
chain([ [ 0, 36, 27 ], [ 0, 30, 34 ], [ 0, 34, 40 ], [ 0, 44, 41 ] ], [ 1.8, 1.6, 1.4, 1.2 ], $stone);
ell(0, 46, 41, 2.6, 3, 2.6, 'gold');

finish();
