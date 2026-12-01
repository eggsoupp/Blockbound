package VoxRead;
# The pack's .vox files as voxels in Roblox axes, the same way
# ../source/export.ps1 reads them (so a rig lines up with the old boxes):
# X = vox x, Y = up (the dense format's z counts down), Z = vox y, front -Z.
# The flat palette swatch on the bottom layer is dropped, and `factor`
# downsamples (a cell is solid when a quarter of it is, most common colour).

use strict;
use warnings;

sub read_file {
	my ($path) = @_;
	open my $fh, '<:raw', $path or die "$path: $!";
	local $/; my $b = <$fh>; close $fh;
	return substr($b, 0, 4) eq 'VOX ' ? magica($b) : dense($b, $path);
}

# Build-engine dense: int32 sx, sy, sz; x-major bytes, z inner, 255 empty; 6-bit palette.
sub dense {
	my ($b, $path) = @_;
	my ($sx, $sy, $sz) = unpack('V3', $b);
	my $n = $sx * $sy * $sz;
	die "unexpected size: $path\n" unless 12 + $n + 768 == length $b;
	my @pal = (undef);
	for my $i (0 .. 255) {
		my @c = unpack('C3', substr($b, 12 + $n + $i * 3, 3));
		push @pal, [ map { $_ * 4 > 255 ? 255 : $_ * 4 } @c ];
	}
	my %g; my $o = 12;
	my @bytes = unpack('C*', substr($b, 12, $n));
	for my $x (0 .. $sx - 1) { for my $y (0 .. $sy - 1) { for my $z (0 .. $sz - 1) {
		my $c = $bytes[$o++ - 12];
		$g{"$x,$y,$z"} = $c + 1 if $c != 255;
	} } }
	return { size => [ $sx, $sy, $sz ], grid => \%g, pal => \@pal };
}

# MagicaVoxel is z-up; turned into the dense convention (z counting down).
sub magica {
	my ($b) = @_;
	my ($size, $raw, $count, @pal);
	my $p = 20;
	while ($p + 12 <= length $b) {
		my ($id, $n, $m) = (substr($b, $p, 4), unpack('V2', substr($b, $p + 4, 8)));
		my $c = $p + 12;
		$size ||= [ unpack('V3', substr($b, $c, 12)) ] if $id eq 'SIZE';
		if ($id eq 'XYZI' && !defined $raw) { $count = unpack('V', substr($b, $c, 4)); $raw = $c + 4 }
		if ($id eq 'RGBA') { @pal = (undef, map { [ unpack('C3', substr($b, $c + $_ * 4, 3)) ] } 0 .. 255) }
		$p = $c + $n + $m;
	}
	my %g; my $sz = $size->[2];
	for my $i (0 .. $count - 1) {
		my ($x, $y, $z, $c) = unpack('C4', substr($b, $raw + $i * 4, 4));
		$g{ "$x,$y," . ($sz - 1 - $z) } = $c;
	}
	return { size => $size, grid => \%g, pal => \@pal };
}

sub drop_swatch {
	my ($v) = @_;
	my $g = $v->{grid}; my $sz = $v->{size}[2];
	my %seen; my $removed = 0;
	for my $start (keys %$g) {
		next if $seen{$start};
		my @comp = ($start); $seen{$start} = 1;
		my ($zmin, $zmax) = (1e9, -1);
		for (my $i = 0; $i < @comp; $i++) {
			my ($x, $y, $z) = split /,/, $comp[$i];
			$zmin = $z if $z < $zmin; $zmax = $z if $z > $zmax;
			for ([ 1, 0, 0 ], [ -1, 0, 0 ], [ 0, 1, 0 ], [ 0, -1, 0 ], [ 0, 0, 1 ], [ 0, 0, -1 ]) {
				my $k = ($x + $_->[0]) . ',' . ($y + $_->[1]) . ',' . ($z + $_->[2]);
				if (exists $g->{$k} && !$seen{$k}) { $seen{$k} = 1; push @comp, $k }
			}
		}
		if ($zmin >= $sz - 2 && $zmax - $zmin <= 1) { delete $g->{$_} for @comp; $removed += @comp }
	}
	return $removed;
}

sub downsample {
	my ($v, $f) = @_;
	return if $f <= 1;
	my ($sx, $sy, $sz) = @{ $v->{size} };
	my %cells;
	while (my ($k, $c) = each %{ $v->{grid} }) {
		my ($x, $y, $z) = split /,/, $k;
		$cells{ int($x / $f) . ',' . int($y / $f) . ',' . int($z / $f) }{$c}++;
	}
	my $need = int($f * $f * $f / 4) || 1;
	my %g;
	while (my ($k, $hist) = each %cells) {
		my $filled = 0; $filled += $_ for values %$hist;
		next if $filled < $need;
		my ($best) = sort { $hist->{$b} <=> $hist->{$a} || $a <=> $b } keys %$hist;
		$g{$k} = $best;
	}
	$v->{grid} = \%g;
	$v->{size} = [ map { int(($_ + $f - 1) / $f) } $sx, $sy, $sz ];
}

# Voxels in Roblox axes: [X, Y, Z, colour index] with X = x, Y = sz-1-z, Z = y.
sub load {
	my ($path, $factor) = @_;
	my $v = read_file($path);
	my $removed = drop_swatch($v);
	downsample($v, $factor // 1);
	my $sz = $v->{size}[2];
	my @vox;
	while (my ($k, $c) = each %{ $v->{grid} }) {
		my ($x, $y, $z) = split /,/, $k;
		push @vox, [ $x, $sz - 1 - $z, $y, $c ];
	}
	return { dims => [ $v->{size}[0], $sz, $v->{size}[1] ], vox => \@vox, pal => $v->{pal}, removed => $removed };
}

1;
