using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

// Générateur de textures du lot hôtel : papier peint défraîchi, ligne de crue,
// moquette détrempée, plafond taché, moisissure, voile de boue.
// Toutes les textures sont raccordables horizontalement (et verticalement si répétées).
public class Img
{
    public int W, H;
    public double[] R, G, B, A;
    public Img(int w, int h)
    {
        W = w; H = h; R = new double[w * h]; G = new double[w * h]; B = new double[w * h]; A = new double[w * h];
        for (int i = 0; i < w * h; i++) A[i] = 1;
    }
    public void Set(int x, int y, double r, double g, double b) { int i = y * W + x; R[i] = r; G[i] = g; B[i] = b; }
    public void Mix(int x, int y, double r, double g, double b, double t)
    {
        if (t <= 0) return; if (t > 1) t = 1;
        int i = y * W + x; R[i] += (r - R[i]) * t; G[i] += (g - G[i]) * t; B[i] += (b - B[i]) * t;
    }
    public void Mul(int x, int y, double k) { int i = y * W + x; R[i] *= k; G[i] *= k; B[i] *= k; }
    public void Save(string path)
    {
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData d = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        byte[] buf = new byte[W * H * 4];
        for (int i = 0; i < W * H; i++)
        {
            buf[i * 4 + 0] = C(B[i]); buf[i * 4 + 1] = C(G[i]); buf[i * 4 + 2] = C(R[i]); buf[i * 4 + 3] = C(A[i] * 255);
        }
        // LockBits : on recopie ligne à ligne (Stride peut différer de W*4)
        for (int y = 0; y < H; y++) Marshal.Copy(buf, y * W * 4, d.Scan0 + y * d.Stride, W * 4);
        bmp.UnlockBits(d);
        bmp.Save(path, ImageFormat.Png);
        bmp.Dispose();
    }
    static byte C(double v) { if (v < 0) v = 0; if (v > 255) v = 255; return (byte)(v + 0.5); }
}

public static class Tex
{
    static double Hash(int x, int y, int seed)
    {
        unchecked
        {
            uint h = (uint)(x * 374761393 + y * 668265263 + seed * 1442695041);
            h = (h ^ (h >> 13)) * 1274126177u; h ^= h >> 16;
            return (h & 0xFFFFFF) / 16777215.0;
        }
    }
    // Bruit de valeur périodique (px, py : période en mailles ; 0 = pas de raccord)
    public static double Noise(double x, double y, int px, int py, int seed)
    {
        int x0 = (int)Math.Floor(x), y0 = (int)Math.Floor(y);
        double fx = x - x0, fy = y - y0;
        double sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
        int x1 = x0 + 1, y1 = y0 + 1;
        if (px > 0) { x0 = ((x0 % px) + px) % px; x1 = ((x1 % px) + px) % px; }
        if (py > 0) { y0 = ((y0 % py) + py) % py; y1 = ((y1 % py) + py) % py; }
        double a00 = Hash(x0, y0, seed), a10 = Hash(x1, y0, seed), a01 = Hash(x0, y1, seed), a11 = Hash(x1, y1, seed);
        return (a00 * (1 - sx) + a10 * sx) * (1 - sy) + (a01 * (1 - sx) + a11 * sx) * sy;
    }
    // u, v dans [0,1) ; fréquences de base en mailles par tuile
    public static double Fbm(double u, double v, int fx, int fy, int oct, int seed, bool wrapY)
    {
        double sum = 0, amp = 1, norm = 0;
        for (int o = 0; o < oct; o++)
        {
            sum += amp * Noise(u * fx, v * fy, fx, wrapY ? fy : 0, seed + o * 31);
            norm += amp; amp *= 0.5; fx *= 2; fy *= 2;
        }
        return sum / norm;
    }
    static double Smooth(double e0, double e1, double x) { double t = (x - e0) / (e1 - e0); if (t < 0) t = 0; if (t > 1) t = 1; return t * t * (3 - 2 * t); }
    static double Frac(double x) { return x - Math.Floor(x); }
    static double Lerp(double a, double b, double t) { return a + (b - a) * t; }

    // ------------------------------------------------------------------
    // Dégâts communs à un mur : h = hauteur monde (studs), u dans [0,1) le long du mur.
    // flood = hauteur de la crue. tileW = largeur de la tuile en studs.
    // ------------------------------------------------------------------
    static void WaterDamage(Img im, int x, int y, double u, double h, double flood, double tileW, double hTop, int seed)
    {
        double studs = tileW;
        // limite déchiquetée de la ligne
        double jag = (Fbm(u, 0.37, (int)(studs * 1.5), 1, 4, seed + 5, false) - 0.5) * 0.22;
        double line = flood + jag;
        double d = h - line; // > 0 au-dessus de la ligne
        // sous la ligne : papier/bois gorgé d'eau, brun, plus sombre près de la ligne
        if (d < 0)
        {
            double depth = -d;
            double blot = Fbm(u, h / 6.0, (int)(studs * 0.8), 3, 4, seed + 9, false);
            double k = 0.52 - 0.10 * Smooth(0, 0.6, depth) * (1 - depth / 6) - 0.12 * (blot - 0.5);
            im.Mul(x, y, k);
            im.Mix(x, y, 92, 72, 46, 0.35 + 0.2 * blot);
            // laisses plus anciennes : traits clairs (sel) puis sombres, déchiquetés
            double[] old = { 0.55, 1.15, 1.9 };
            for (int i = 0; i < old.Length; i++)
            {
                double lj = line - old[i] + (Fbm(u, 0.71 + i, (int)(studs * 2), 1, 3, seed + 20 + i, false) - 0.5) * 0.25;
                double dd = Math.Abs(h - lj);
                if (dd < 0.05) im.Mix(x, y, 150, 138, 104, 0.35 * (1 - dd / 0.05));
                else if (h < lj && lj - h < 0.12) im.Mul(x, y, 0.88);
            }
            // coulures verticales qui partent de la ligne
            double col = Fbm(u, 0.13, (int)(studs * 5), 1, 2, seed + 40, false);
            if (col > 0.62) { double len = (col - 0.62) * 9; if (depth < len) im.Mul(x, y, 0.82 + 0.1 * depth / len); }
        }
        // bande nette de la ligne : noir brunâtre, épaisse
        if (d < 0 && d > -0.2) im.Mix(x, y, 30, 22, 14, 0.85);
        // franges de sel et de limon juste au-dessus
        if (d >= 0 && d < 0.07) im.Mix(x, y, 176, 166, 132, 0.8);
        else if (d >= 0.07 && d < 0.5)
        {
            // auréole qui a « bu » au-dessus de la ligne
            double wick = Fbm(u, 0.5, (int)(studs * 3), 1, 3, seed + 60, false);
            double reach = 0.15 + wick * 0.45;
            if (d < reach) im.Mix(x, y, 120, 96, 60, 0.35 * (1 - d / reach));
        }
        // moisissure : taches vert-noir en grappes près de la ligne et en bas
        double mask = Fbm(u, h / 4.0, (int)(studs * 0.9), 4, 3, seed + 80, false);
        double near = Math.Max(1 - Math.Abs(d) / 1.4, 0) + (h < 1.2 ? 0.5 : 0) + (h > hTop - 1.0 ? 0.6 * Smooth(hTop - 1.0, hTop, h) : 0);
        double spots = Fbm(u, h / 2.0, (int)(studs * 10), 20, 2, seed + 90, false);
        double mm = mask * near;
        if (mm > 0.3) im.Mix(x, y, 30, 38, 24, Smooth(0.3, 0.6, mm) * (0.25 + 0.6 * Smooth(0.45, 0.75, spots)));
    }

    static void Aging(Img im, int x, int y, double u, double h, double tileW, double hTop, int seed)
    {
        double low = Fbm(u, h / 8.0, (int)Math.Max(1, tileW / 3), 3, 4, seed + 100, false);
        double mid = Fbm(u, h / 3.0, (int)Math.Max(2, tileW), 4, 4, seed + 101, false);
        im.Mul(x, y, 0.72 + 0.32 * low + 0.12 * (mid - 0.5));
        // jaunissement
        im.Mix(x, y, 160, 138, 86, 0.22 + 0.16 * low);
        // fumée/suie sous le plafond
        if (h > hTop - 3.0) im.Mul(x, y, 1 - 0.35 * Smooth(hTop - 3.0, hTop, h));
        // coulures depuis le plafond (fuites de l'étage du dessus)
        double col = Fbm(u, 0.91, (int)(tileW * 4), 1, 3, seed + 130, false);
        if (col > 0.6)
        {
            double len = (col - 0.6) * 18;
            double from = hTop - h;
            if (from < len) im.Mix(x, y, 92, 72, 46, 0.45 * (1 - from / len) * Smooth(0.6, 0.66, col));
        }
        // auréoles d'humidité au-dessus de la crue : fond brun diffus, bord plus sombre et flou
        double ring = Fbm(u, h / 5.0, (int)Math.Max(1, tileW / 2.5), 2, 4, seed + 120, false);
        if (ring > 0.58) im.Mix(x, y, 118, 92, 56, 0.28 * Smooth(0.58, 0.68, ring));
        double rd = Math.Abs(ring - 0.66);
        if (rd < 0.02) im.Mix(x, y, 92, 68, 40, 0.35 * (1 - rd / 0.02));
        // grain
        double g = Hash(x, y, seed + 7) - 0.5;
        im.Mul(x, y, 1 + g * 0.07);
    }

    // Papier peint à rayures « 1930 », défraîchi et jauni, avec la ligne de crue.
    // h0..h1 = hauteurs couvertes par l'image (de bas en haut).
    public static void RoomWallpaper(string path, int w, int hpx, double tileW, double h0, double h1, double flood, int seed)
    {
        Img im = new Img(w, hpx);
        double period = 1.6;
        for (int y = 0; y < hpx; y++)
        {
            double h = h1 - (y + 0.5) / hpx * (h1 - h0);
            for (int x = 0; x < w; x++)
            {
                double u = (x + 0.5) / w;
                double s = u * tileW;
                double t = Frac(s / period);
                double r, g, b;
                if (t < 0.44) { r = 150; g = 150; b = 112; }            // bande claire (vert passé, jauni)
                else if (t < 0.48) { r = 140; g = 120; b = 74; }        // filet doré terni
                else if (t < 0.96) { r = 108; g = 114; b = 84; }        // bande sombre
                else { r = 140; g = 120; b = 74; }
                // motif discret dans la bande claire : petites feuilles en losange
                if (t < 0.44)
                {
                    double cy = Frac(h / 0.8 + (Math.Floor(s / period) % 2) * 0.5);
                    double dx = Math.Abs(t - 0.22) / 0.22, dy = Math.Abs(cy - 0.5) * 2;
                    if (dx * 0.55 + dy * 0.45 < 0.32) { r -= 18; g -= 14; b -= 12; }
                }
                // lés de papier : joint tous les 3,2 studs
                double seam = Frac(s / 3.2);
                if (seam < 0.006 || seam > 0.994) { r *= 0.7; g *= 0.7; b *= 0.7; }
                else if (seam < 0.014) { r *= 1.08; g *= 1.08; b *= 1.08; }
                im.Set(x, y, r, g, b);
                Aging(im, x, y, u, h, tileW, h1, seed);
                WaterDamage(im, x, y, u, h, flood, tileW, h1, seed);
            }
        }
        im.Save(path);
    }

    // Mur de couloir complet (plinthe, lambris, cimaise, papier peint, corniche), 0..hTop.
    public static void CorridorWall(string path, int w, int hpx, double tileW, double hTop, double flood,
        int wr, int wg, int wb, int lr, int lg, int lb, int seed)
    {
        Img im = new Img(w, hpx);
        // couleur du papier : couleur du thème, désaturée et jaunie
        double gray = (wr + wg + wb) / 3.0;
        double pr = Lerp(wr, gray, 0.45) * 0.86 + 14, pg = Lerp(wg, gray, 0.45) * 0.84 + 10, pb = Lerp(wb, gray, 0.45) * 0.74;
        double lgray = (lr + lg + lb) / 3.0;
        double wdr = Lerp(lr, lgray, 0.3), wdg = Lerp(lg, lgray, 0.3), wdb = Lerp(lb, lgray, 0.3);
        for (int y = 0; y < hpx; y++)
        {
            double h = hTop - (y + 0.5) / hpx * hTop;
            for (int x = 0; x < w; x++)
            {
                double u = (x + 0.5) / w;
                double s = u * tileW;
                double r, g, b;
                if (h < 0.6)
                {   // plinthe
                    r = wdr * 0.6; g = wdg * 0.6; b = wdb * 0.6;
                    if (h > 0.5) { r *= 1.25; g *= 1.25; b *= 1.25; }
                }
                else if (h < 3.2)
                {   // lambris à panneaux (2 studs), moulures
                    r = wdr; g = wdg; b = wdb;
                    double ps = Frac(s / 2.0) * 2.0; // 0..2
                    double ph = h - 0.6;              // 0..2.6
                    double inX = Math.Min(ps - 0.25, 1.75 - ps), inY = Math.Min(ph - 0.3, 2.3 - ph);
                    double inside = Math.Min(inX, inY);
                    if (inside > 0) { r *= 0.92; g *= 0.92; b *= 0.92; }
                    if (inside > -0.05 && inside < 0.0) { r *= 1.25; g *= 1.25; b *= 1.25; }
                    if (inside >= 0 && inside < 0.05) { r *= 0.7; g *= 0.7; b *= 0.7; }
                    // veinage
                    double grain = Fbm(u, h / 3, (int)(tileW * 6), 1, 3, seed + 3, false);
                    r *= 0.9 + grain * 0.2; g *= 0.9 + grain * 0.2; b *= 0.9 + grain * 0.2;
                }
                else if (h < 3.45)
                {   // cimaise (aussi en relief dans le jeu)
                    r = wdr * 1.15; g = wdg * 1.15; b = wdb * 1.15;
                }
                else if (h < hTop - 0.45)
                {   // papier peint : rayure large + médaillons en losange
                    r = pr; g = pg; b = pb;
                    double t = Frac(s / 2.0);
                    if (t > 0.46 && t < 0.54) { r *= 0.84; g *= 0.84; b *= 0.84; }
                    double cy = Frac((h - 3.45) / 1.4);
                    double dx = Math.Abs(t - 0.0 < 0.5 ? t : t - 1.0) / 0.5;
                    double dx2 = Math.Abs(Frac(s / 2.0 + 0.5) - 0.5) * 2;
                    double dy = Math.Abs(cy - 0.5) * 2;
                    double diamond = dx2 * 0.6 + dy * 0.4;
                    if (diamond < 0.34) { r *= 0.86; g *= 0.86; b *= 0.86; }
                    if (Math.Abs(diamond - 0.34) < 0.018) { r *= 1.1; g *= 1.06; b *= 0.95; }
                    double seam = Frac(s / 4.0);
                    if (seam < 0.004 || seam > 0.996) { r *= 0.7; g *= 0.7; b *= 0.7; }
                }
                else
                {   // corniche peinte
                    r = 186; g = 178; b = 160;
                    if (h < hTop - 0.3) { r *= 0.75; g *= 0.75; b *= 0.75; }
                }
                im.Set(x, y, r, g, b);
                if (h >= 3.45) Aging(im, x, y, u, h, tileW, hTop, seed);
                else
                {
                    double low = Fbm(u, h / 4.0, (int)(tileW / 2), 2, 3, seed + 100, false);
                    im.Mul(x, y, 0.85 + 0.2 * low);
                    double gr = Hash(x, y, seed + 7) - 0.5; im.Mul(x, y, 1 + gr * 0.05);
                }
                WaterDamage(im, x, y, u, h, flood, tileW, hTop, seed);
            }
        }
        im.Save(path);
    }

    // Moquette de couloir détrempée (raccord dans les deux sens)
    public static void Carpet(string path, int n, double tileW, int cr, int cg, int cb, int seed)
    {
        Img im = new Img(n, n);
        double gray = (cr + cg + cb) / 3.0;
        double br = Lerp(cr, gray, 0.4) * 0.85, bg = Lerp(cg, gray, 0.4) * 0.85, bb = Lerp(cb, gray, 0.4) * 0.8;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                double u = (x + 0.5) / n, v = (y + 0.5) / n;
                double s = u * tileW, t = v * tileW;
                double r = br, g = bg, b = bb;
                // motif : treillis de losanges et rosettes dorées passées
                double a = Frac((s + t) / 2.0), c = Frac((s - t) / 2.0);
                double lat = Math.Min(Math.Min(a, 1 - a), Math.Min(c, 1 - c));
                if (lat < 0.05) { r = Lerp(r, 150, 0.45); g = Lerp(g, 120, 0.45); b = Lerp(b, 70, 0.45); }
                double cx = Frac(s / 2.0) - 0.5, cyy = Frac(t / 2.0) - 0.5;
                double rr = Math.Sqrt(cx * cx + cyy * cyy);
                double petals = Math.Abs(Math.Cos(Math.Atan2(cyy, cx) * 4));
                if (rr < 0.12 + 0.08 * petals) { r = Lerp(r, 140, 0.35); g = Lerp(g, 112, 0.35); b = Lerp(b, 66, 0.35); }
                if (rr < 0.05) { r *= 0.7; g *= 0.7; b *= 0.7; }
                im.Set(x, y, r, g, b);
                // poils : grain fin
                double pile = Hash(x, y, seed) - 0.5; im.Mul(x, y, 1 + pile * 0.16);
                // usure au centre du passage et taches de boue / d'eau
                double wet = Fbm(u, v, 3, 3, 5, seed + 11, true);
                im.Mul(x, y, 0.72 + 0.35 * wet);
                double mud = Fbm(u, v, 4, 4, 4, seed + 21, true);
                if (mud > 0.58) im.Mix(x, y, 58, 46, 32, 0.65 * Smooth(0.58, 0.68, mud));
                if (Math.Abs(mud - 0.56) < 0.008) im.Mix(x, y, 120, 104, 76, 0.5); // auréole séchée
                double moss = Fbm(u, v, 6, 6, 3, seed + 31, true);
                if (moss > 0.7) im.Mix(x, y, 30, 40, 26, 0.6 * Smooth(0.7, 0.78, moss));
            }
        im.Save(path);
    }

    // Plafond de plâtre taché (raccord dans les deux sens)
    public static void Ceiling(string path, int n, int seed)
    {
        Img im = new Img(n, n);
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                double u = (x + 0.5) / n, v = (y + 0.5) / n;
                double base0 = Fbm(u, v, 4, 4, 5, seed, true);
                im.Set(x, y, 150 + 30 * base0, 144 + 28 * base0, 128 + 24 * base0);
                double st = Fbm(u, v, 2, 2, 5, seed + 3, true);
                if (st > 0.55) im.Mix(x, y, 110, 84, 50, 0.6 * Smooth(0.55, 0.7, st));
                for (int k = 0; k < 3; k++)
                    if (Math.Abs(st - (0.56 + k * 0.05)) < 0.006) im.Mix(x, y, 84, 60, 34, 0.6);
                double moss = Fbm(u, v, 5, 5, 3, seed + 9, true);
                if (moss > 0.68 && st > 0.5) im.Mix(x, y, 30, 38, 26, 0.7 * Smooth(0.68, 0.74, moss));
                double cr = Fbm(u, v, 12, 12, 2, seed + 13, true);
                if (Math.Abs(cr - 0.5) < 0.004) im.Mul(x, y, 0.6); // fissures fines
                double gr = Hash(x, y, seed + 7) - 0.5; im.Mul(x, y, 1 + gr * 0.05);
            }
        im.Save(path);
    }

    // Moisissure d'angle (transparente) : traînée verticale, plus dense en haut et en bas
    public static void Mould(string path, int w, int h, int seed)
    {
        Img im = new Img(w, h);
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                double u = (x + 0.5) / w, v = (y + 0.5) / h;
                double edge = 1 - u; // dense contre l'angle (bord gauche)
                double ends = Math.Max(Smooth(0.35, 0.0, v), Smooth(0.6, 1.0, v));
                double n0 = Fbm(u, v, 3, 6, 5, seed, false);
                double dens = edge * 0.9 + ends * 0.5 + (n0 - 0.5) * 0.9 - 0.45;
                double sp = Fbm(u, v, 16, 32, 2, seed + 5, false);
                double a = Smooth(0.0, 0.35, dens) * (0.55 + 0.45 * sp);
                if (sp > 0.62) a = Math.Min(1, a + 0.3);
                int i = y * w + x;
                im.R[i] = 22 + 14 * n0; im.G[i] = 30 + 16 * n0; im.B[i] = 20 + 8 * n0; im.A[i] = a * 0.95;
            }
        im.Save(path);
    }

    // Auréole d'eau (transparente) : anneaux bruns concentriques irréguliers
    public static void Stain(string path, int n, int seed)
    {
        Img im = new Img(n, n);
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                double u = (x + 0.5) / n - 0.5, v = (y + 0.5) / n - 0.5;
                double rr = Math.Sqrt(u * u + v * v) * 2;
                double ang = Math.Atan2(v, u);
                double wob = (Fbm((ang / (2 * Math.PI)) + 0.5, 0.3, 8, 1, 4, seed, false) - 0.5) * 0.35;
                double r2 = rr + wob;
                double a = 0;
                if (r2 < 0.85) a = 0.32 + 0.2 * Fbm((x + 0.5) / n, (y + 0.5) / n, 6, 6, 3, seed + 4, false);
                for (int k = 0; k < 4; k++)
                {
                    double ringR = 0.85 - k * 0.2;
                    double dd = Math.Abs(r2 - ringR);
                    if (dd < 0.025) a = Math.Max(a, 0.85 * (1 - dd / 0.025));
                }
                if (r2 > 0.9) a = 0;
                int i = y * n + x;
                im.R[i] = 96; im.G[i] = 70; im.B[i] = 40; im.A[i] = a;
            }
        im.Save(path);
    }

    // Voile de boue séchée (transparent, raccordable) pour le bas des meubles et les sols
    public static void Silt(string path, int n, int seed)
    {
        Img im = new Img(n, n);
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                double u = (x + 0.5) / n, v = (y + 0.5) / n;
                double f = Fbm(u, v, 4, 4, 5, seed, true);
                double cr = Fbm(u, v, 10, 10, 3, seed + 2, true);
                double a = Smooth(0.42, 0.62, f) * 0.75;
                if (Math.Abs(cr - 0.5) < 0.01 && a > 0.2) a *= 0.3; // craquelures
                int i = y * n + x;
                im.R[i] = 104 + 20 * cr; im.G[i] = 88 + 16 * cr; im.B[i] = 62 + 10 * cr; im.A[i] = a;
            }
        im.Save(path);
    }
}
