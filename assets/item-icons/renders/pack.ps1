param([string]$Dir, [string]$NamesCsv, [string]$OutPng, [string]$OutLua)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
public static class Packer {
  static int[] Read(Bitmap b, out int w, out int h) {
    w = b.Width; h = b.Height;
    var d = b.LockBits(new Rectangle(0,0,w,h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    var px = new int[w*h];
    System.Runtime.InteropServices.Marshal.Copy(d.Scan0, px, 0, w*h);
    b.UnlockBits(d);
    return px;
  }
  // Returns top-left of the two magenta marker clusters.
  public static int[] Markers(int[] px, int w, int h) {
    int ax=-1, ay=-1, bx=-1, by=-1;
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
      int c = px[y*w+x]; int r=(c>>16)&255, g=(c>>8)&255, bl=c&255;
      if (r>230 && g<40 && bl>230) {
        if (ax<0) { ax=x; ay=y; }
        // bottom-right cluster: the last one found far from the first
        if (Math.Abs(x-ax)>100 && (bx<0)) { bx=x; by=y; }
      }
    }
    // refine bx to min x of that cluster row
    return new int[]{ax,ay,bx,by};
  }
  public static string Pack(string dir, string namesCsv, string outPng, int cols, int rows, int logicalCell, int lx1, int ly1, int lx2, int ly2, int gx, int gy) {
    var names = namesCsv.Split(',');
    var log = new System.Text.StringBuilder();
    int perPage = cols*rows;
    int pages = (names.Length + perPage - 1)/perPage;
    double scale = 0; int S = 0;
    var cells = new List<int[]>(); var sizes = new List<int>();
    for (int p=1;p<=pages;p++) {
      int w,h,w2,h2;
      var B = Read(new Bitmap(System.IO.Path.Combine(dir, "p"+p+"_black.png")), out w, out h);
      var W = Read(new Bitmap(System.IO.Path.Combine(dir, "p"+p+"_white.png")), out w2, out h2);
      var m = Markers(B,w,h); var m2 = Markers(W,w2,h2);
      log.AppendFormat("page {0} markers black {1},{2} {3},{4} white {5},{6} {7},{8}\n", p, m[0],m[1],m[2],m[3], m2[0],m2[1],m2[2],m2[3]);
      scale = (double)(m[2]-m[0])/(lx2-lx1);
      double scaleY = (double)(m[3]-m[1])/(ly2-ly1);
      log.AppendFormat("scale {0:F4} {1:F4}\n", scale, scaleY);
      double ox = m[0] + (gx-lx1)*scale, oy = m[1] + (gy-ly1)*scaleY;
      S = (int)Math.Round(logicalCell*scale);
      for (int i=0;i<perPage;i++) {
        int idx=(p-1)*perPage+i; if (idx>=names.Length) break;
        int r=i/cols, c=i%cols;
        int x0=(int)Math.Round(ox+c*logicalCell*scale), y0=(int)Math.Round(oy+r*logicalCell*scaleY);
        var cell = new int[S*S];
        for (int y=0;y<S;y++) for (int x=0;x<S;x++) {
          int b = B[(y0+y)*w+(x0+x)], wt = W[(y0+y)*w+(x0+x)];
          int br=(b>>16)&255, bg=(b>>8)&255, bb=b&255;
          int wr=(wt>>16)&255, wg=(wt>>8)&255, wb=wt&255;
          double a = 1.0 - ((wr-br)+(wg-bg)+(wb-bb))/(3.0*255.0);
          if (a < 0.02) { cell[y*S+x]=0; continue; }
          if (a > 1) a = 1;
          int rr=(int)Math.Min(255, Math.Round(br/a)), gg=(int)Math.Min(255, Math.Round(bg/a)), bbb=(int)Math.Min(255, Math.Round(bb/a));
          int aa=(int)Math.Round(a*255);
          cell[y*S+x]=(aa<<24)|(rr<<16)|(gg<<8)|bbb;
        }
        cells.Add(cell);
      }
    }
    int pad=2, pitch=S+pad*2, acols=8, arows=(names.Length+acols-1)/acols;
    int AW=acols*pitch, AH=arows*pitch;
    var atlas = new int[AW*AH];
    var lua = new System.Text.StringBuilder();
    for (int k=0;k<cells.Count;k++) {
      int ac=k%acols, ar=k/acols, bx=ac*pitch+pad, by=ar*pitch+pad;
      for (int y=0;y<S;y++) for (int x=0;x<S;x++) atlas[(by+y)*AW+(bx+x)] = cells[k][y*S+x];
      lua.AppendFormat("\t\t{0} = Vector2.new({1}, {2}),\n", names[k], bx, by);
    }
    var outB = new Bitmap(AW, AH, PixelFormat.Format32bppArgb);
    var dd = outB.LockBits(new Rectangle(0,0,AW,AH), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    System.Runtime.InteropServices.Marshal.Copy(atlas, 0, dd.Scan0, AW*AH);
    outB.UnlockBits(dd);
    outB.Save(outPng, ImageFormat.Png);
    log.AppendFormat("cell={0} atlas={1}x{2} count={3}\n", S, AW, AH, cells.Count);
    log.Append("LUA\n").Append(lua.ToString());
    return log.ToString();
  }
}
"@
[Packer]::Pack($Dir, $NamesCsv, $OutPng, 12, 3, 96, 2, 62, 1166, 362, 10, 70)
