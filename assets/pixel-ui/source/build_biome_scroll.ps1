# Builds assets/pixel-ui/sprites/biome_scroll.png: the biome-entry scroll's art
# at 1x (shown Pixelated at 3x), deterministic, no inputs.
#
#   paper  (0, 0)   168 x 44   aged sheet, torn top/bottom, stains, specks
#   roll   (172, 0)  12 x 56   rolled paper on a dark wooden dowel
#
# Usage: powershell -ExecutionPolicy Bypass -File build_biome_scroll.ps1 [outPath] [previewPath]

param(
	[string]$Out = (Join-Path $PSScriptRoot "..\sprites\biome_scroll.png"),
	[string]$Preview = ""
)

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;

public static class ScrollArt {
	public const int PW = 168, PH = 44, RW = 12, RH = 56, RX = 172;

	static Color C(int r, int g, int b) { return Color.FromArgb(255, r, g, b); }

	// Parchment, darkest to lightest.
	static readonly Color[] Ramp = {
		C(64, 38, 20), C(92, 58, 30), C(122, 84, 46), C(152, 112, 66),
		C(178, 142, 90), C(200, 168, 116), C(218, 190, 140), C(232, 210, 164)
	};
	static readonly Color Line = C(52, 30, 16);
	static readonly Color[] Wood = { C(34, 18, 10), C(62, 36, 20), C(92, 56, 30), C(126, 80, 44), C(160, 108, 62) };

	static double Hash(int x, int y, int s) {
		unchecked {
			uint h = (uint)(x * 374761393 + y * 668265263 + s * 1442695041);
			h = (h ^ (h >> 13)) * 1274126177u;
			h ^= h >> 16;
			return (h & 0xFFFFFF) / 16777216.0;
		}
	}

	static double Noise(double x, double y, int s) {
		int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y);
		double fx = x - xi, fy = y - yi;
		fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
		double a = Hash(xi, yi, s), b = Hash(xi + 1, yi, s), c = Hash(xi, yi + 1, s), d = Hash(xi + 1, yi + 1, s);
		return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
	}

	static readonly double[,] Bayer = { { 0.0, 0.5 }, { 0.75, 0.25 } };

	static Color Shade(double lum, int x, int y) {
		lum += (Bayer[y & 1, x & 1] - 0.375) * 0.07;
		int i = (int)Math.Round(lum * (Ramp.Length - 1));
		return Ramp[Math.Max(0, Math.Min(Ramp.Length - 1, i))];
	}

	// Stains: centre x, centre y, radius (ellipse squashed to 0.6 tall).
	static readonly double[,] Stains = { { 18, 30, 7 }, { 61, 12, 5 }, { 104, 31, 9 }, { 139, 15, 4 }, { 150, 33, 6 }, { 83, 22, 3 } };

	static int Tear(int x, int[,] tears) {
		for (int i = 0; i < tears.GetLength(0); i++) {
			int dx = x - tears[i, 0];
			if (dx >= 0 && dx < tears[i, 1]) return tears[i, 2] - (dx == 0 || dx == tears[i, 1] - 1 ? 1 : 0);
		}
		return 0;
	}

	static void Outline(Bitmap bmp, bool[,] inside, int ox, int w, int h, Color color) {
		for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
			if (!inside[x, y]) continue;
			bool edge = x == 0 || y == 0 || x == w - 1 || y == h - 1
				|| !inside[x - 1, y] || !inside[x + 1, y] || !inside[x, y - 1] || !inside[x, y + 1];
			if (edge) bmp.SetPixel(ox + x, y, color);
		}
	}

	static void Paper(Bitmap bmp) {
		int[,] topTears = { { 23, 2, 3 }, { 97, 3, 2 }, { 141, 2, 3 }, { 46, 1, 2 } };
		int[,] botTears = { { 58, 2, 3 }, { 120, 3, 2 }, { 9, 2, 2 } };
		var inside = new bool[PW, PH];
		for (int x = 0; x < PW; x++) {
			int top = 1 + (int)Math.Round(Noise(x / 6.0, 0, 11) * 2.4) + Tear(x, topTears);
			int bot = PH - 2 - (int)Math.Round(Noise(x / 5.0, 5, 12) * 2.4) - Tear(x, botTears);
			for (int y = 0; y < PH; y++) {
				if (y < top || y > bot) continue;
				inside[x, y] = true;
				double lum = 0.72
					+ (Noise(x / 10.0, y / 10.0, 1) - 0.5) * 0.24
					+ (Noise(x / 3.5, y / 3.5, 2) - 0.5) * 0.10
					+ (Hash(x, y, 3) - 0.5) * 0.06;
				int dy = Math.Min(y - top, bot - y);
				if (dy < 4) lum -= (4 - dy) * 0.055;
				int dx = Math.Min(x, PW - 1 - x);
				if (dx < 10) lum -= (10 - dx) * 0.016;
				for (int s = 0; s < Stains.GetLength(0); s++) {
					double ex = (x - Stains[s, 0]) / Stains[s, 2], ey = (y - Stains[s, 1]) / (Stains[s, 2] * 0.6);
					double d = Math.Sqrt(ex * ex + ey * ey) + (Noise(x / 2.5, y / 2.5, 40 + s) - 0.5) * 0.35;
					if (d < 1.0) lum -= 0.06;
					if (d > 0.82 && d < 1.06) lum -= 0.07;
				}
				if (Noise(x / 14.0, y * 0.9, 5) > 0.80) lum -= 0.05;
				if (Hash(x, y, 9) < 0.012) lum -= 0.20;
				bmp.SetPixel(x, y, Shade(lum, x, y));
			}
		}
		Outline(bmp, inside, 0, PW, PH, Line);
	}

	static void Roll(Bitmap bmp) {
		var inside = new bool[RW, RH];
		var isWood = new bool[RW, RH];
		double[] across = { -0.30, -0.12, 0.02, 0.10, 0.13, 0.10, 0.04, -0.04, -0.14, -0.28 };
		for (int x = 1; x <= 10; x++) {
			int top = 5 + (Hash(x, 0, 31) < 0.3 ? 1 : 0), bot = 50 - (Hash(x, 1, 31) < 0.3 ? 1 : 0);
			for (int y = top; y <= bot; y++) {
				inside[x, y] = true;
				double lum = 0.66 + across[x - 1]
					+ (Noise(y / 4.0, x * 0.3, 21) - 0.5) * 0.14
					+ (Hash(x, y, 22) - 0.5) * 0.05;
				if (y == top || y == bot) lum -= 0.22;
				if (Hash(x, y, 23) < 0.02) lum -= 0.18;
				bmp.SetPixel(RX + x, y, Shade(lum, x, y));
			}
		}
		// Dowel knobs: rows of [first, last] from the outer end inward.
		int[,] knob = { { 3, 8 }, { 2, 9 }, { 1, 10 }, { 2, 9 }, { 4, 7 } };
		for (int r = 0; r < 5; r++) {
			for (int end = 0; end < 2; end++) {
				int y = end == 0 ? r : RH - 1 - r;
				for (int x = knob[r, 0]; x <= knob[r, 1]; x++) {
					inside[x, y] = true; isWood[x, y] = true;
					int tone = x <= 3 ? 4 : x <= 5 ? 3 : x <= 7 ? 2 : 1;
					if (r == 1 && x > 2 && x < 6) tone = 4;
					if (r == 4) tone = Math.Max(1, tone - 1);
					bmp.SetPixel(RX + x, y, Wood[tone]);
				}
			}
		}
		for (int y = 0; y < RH; y++) for (int x = 0; x < RW; x++) {
			if (!inside[x, y]) continue;
			bool edge = x == 0 || y == 0 || x == RW - 1 || y == RH - 1
				|| !inside[x - 1, y] || !inside[x + 1, y] || !inside[x, y - 1] || !inside[x, y + 1];
			if (edge) bmp.SetPixel(RX + x, y, isWood[x, y] ? Wood[0] : Line);
		}
	}

	public static void Build(string path, string preview) {
		var bmp = new Bitmap(RX + RW, RH, PixelFormat.Format32bppArgb);
		using (var g = Graphics.FromImage(bmp)) g.Clear(Color.Transparent);
		Paper(bmp);
		Roll(bmp);
		bmp.Save(path, ImageFormat.Png);

		if (!string.IsNullOrEmpty(preview)) {
			// Open scroll as the game draws it, at 4x on a dark ground.
			int s = 4, w = PW + 2 * RW + 16, h = RH + 16;
			var pv = new Bitmap(w * s, h * s, PixelFormat.Format32bppArgb);
			using (var g = Graphics.FromImage(pv)) {
				g.Clear(Color.FromArgb(255, 40, 46, 38));
				g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.NearestNeighbor;
				g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.Half;
				int px = 8 + RW - 3, py = 8 + (RH - PH) / 2;
				g.DrawImage(bmp, new Rectangle(px * s, py * s, PW * s, PH * s), new Rectangle(0, 0, PW, PH), GraphicsUnit.Pixel);
				g.DrawImage(bmp, new Rectangle(8 * s, 8 * s, RW * s, RH * s), new Rectangle(RX, 0, RW, RH), GraphicsUnit.Pixel);
				g.DrawImage(bmp, new Rectangle((px + PW - 3) * s, 8 * s, RW * s, RH * s), new Rectangle(RX, 0, RW, RH), GraphicsUnit.Pixel);
			}
			pv.Save(preview, ImageFormat.Png);
		}
	}
}
"@

$full = [IO.Path]::GetFullPath($Out)
[ScrollArt]::Build($full, $Preview)
Write-Output "wrote $full"
