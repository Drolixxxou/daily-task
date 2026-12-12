// Daily Task : installateur Windows (un seul fichier .exe, rien à extraire)
// Compilé avec le csc de .NET Framework 4 (présent sur tous les Windows 10 et 11), donc écrit en C# 5.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Daily Task - Installation")]
[assembly: AssemblyProduct("Daily Task")]
[assembly: AssemblyCompany("Drolixxxou")]
[assembly: AssemblyDescription("Installe Daily Task : tes devoirs, sur une seule page")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

namespace DailyTaskSetup
{
    static class Program
    {
        [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

        [STAThread]
        static void Main(string[] args)
        {
            try { SetProcessDPIAware(); } catch { }
            Application.EnableVisualStyles();
            bool desinstaller = false;
            if (args.Length == 2 && args[0] == "/capture") { new Fenetre(false).Captures(args[1]); return; }
            if (args.Length == 1 && args[0] == "/test") { Environment.Exit(new Fenetre(false).Tester(false)); return; }
            if (args.Length == 1 && args[0] == "/test-desinstallation") { Environment.Exit(new Fenetre(true).Tester(true)); return; }
            foreach (string a in args) if (a.Trim().ToLowerInvariant() == "/uninstall") desinstaller = true;
            Application.Run(new Fenetre(desinstaller));
        }
    }

    // ---------------------------------------------------------------- le bonhomme
    class Pose
    {
        public double la1 = 15, la2 = 10, ra1 = -15, ra2 = -10, ll1 = 8, ll2 = 0, rl1 = -8, rl2 = 0, lean = 0, look = 0;
        public int mouth = 0;   // 0 sourire, 1 grand sourire, 2 bouche « o », 3 triste

        public Pose Copie() { return (Pose)MemberwiseClone(); }

        static double L(double a, double b, double t) { return a + (b - a) * t; }

        public static Pose Melange(Pose a, Pose b, double t)
        {
            if (t < 0) t = 0; if (t > 1) t = 1;
            Pose o = new Pose();
            o.la1 = L(a.la1, b.la1, t); o.la2 = L(a.la2, b.la2, t); o.ra1 = L(a.ra1, b.ra1, t); o.ra2 = L(a.ra2, b.ra2, t);
            o.ll1 = L(a.ll1, b.ll1, t); o.ll2 = L(a.ll2, b.ll2, t); o.rl1 = L(a.rl1, b.rl1, t); o.rl2 = L(a.rl2, b.rl2, t);
            o.lean = L(a.lean, b.lean, t); o.look = L(a.look, b.look, t);
            o.mouth = t < .5 ? a.mouth : b.mouth;
            return o;
        }

        public static Pose Repos(double t)
        {
            Pose p = new Pose();
            p.la1 = 15 + Math.Sin(t * 2.2) * 3; p.ra1 = -15 - Math.Sin(t * 2.2) * 3;
            return p;
        }

        public static Pose Marche(double ph)
        {
            double s = Math.Sin(ph);
            Pose p = new Pose();
            p.ll1 = s * 32; p.ll2 = Math.Max(0, -s) * 25; p.rl1 = -s * 32; p.rl2 = Math.Max(0, s) * 25;
            p.la1 = -s * 25; p.la2 = 15; p.ra1 = s * 25; p.ra2 = -15; p.lean = 4;
            return p;
        }

        public static Pose Coucou(double t)
        {
            Pose p = new Pose();
            p.ra1 = -150; p.ra2 = -20 + Math.Sin(t * 14) * 28; p.mouth = 1;
            return p;
        }

        public static Pose Parle(double t)
        {
            Pose p = new Pose();
            p.la1 = 40 + Math.Sin(t * 5) * 10; p.la2 = 60; p.ra1 = -25; p.ra2 = -10;
            p.mouth = ((int)(t * 7)) % 2 == 0 ? 2 : 0;
            return p;
        }

        public static Pose Montre(double t)   // montre la droite (le bouton)
        {
            Pose p = new Pose();
            p.la1 = 92 + Math.Sin(t * 6) * 4; p.la2 = -4; p.look = 4; p.mouth = 1;
            return p;
        }

        public static Pose Yes(double t)
        {
            Pose p = new Pose();
            p.la1 = 150; p.la2 = 5 + Math.Sin(t * 16) * 6; p.ra1 = -150; p.ra2 = -5 - Math.Sin(t * 16) * 6;
            p.mouth = 1; p.ll1 = 12; p.rl1 = -12;
            return p;
        }

        public static Pose Victoire(double t)
        {
            Pose p = new Pose();
            p.la1 = 150 + Math.Sin(t * 7) * 25; p.ra1 = -150 + Math.Sin(t * 7) * 25; p.la2 = 0; p.ra2 = 0;
            p.ll1 = 18 * Math.Sin(t * 7); p.rl1 = -18 * Math.Sin(t * 7); p.mouth = 1;
            return p;
        }
    }

    class Bouton
    {
        public RectangleF R;
        public string Texte;
        public bool Principal;
        public Action Clic;
        public int Graine;
        public Bouton(RectangleF r, string texte, bool principal, int graine, Action clic) { R = r; Texte = texte; Principal = principal; Graine = graine; Clic = clic; }
    }

    class Case
    {
        public RectangleF R;
        public string Texte;
        public bool Cochee;
        public Case(RectangleF r, string texte, bool cochee) { R = r; Texte = texte; Cochee = cochee; }
    }

    class Etape
    {
        public string Bulle, Statut;
        public Action Faire;
        public Etape(string bulle, string statut, Action faire) { Bulle = bulle; Statut = statut; Faire = faire; }
    }

    enum Page { Accueil, Installation, Fini, Erreur, DesinstQuestion, Desinstallation, DesinstFini }

    // ---------------------------------------------------------------- la fenêtre
    class Fenetre : Form
    {
        const float W = 720, H = 460;
        static readonly Color Encre = Color.FromArgb(22, 22, 26);
        static readonly Color Papier = Color.White;
        static readonly Color Ligne = Color.FromArgb(226, 233, 244);
        static readonly Color Marge = Color.FromArgb(246, 196, 196);
        static readonly Color Orange = Color.FromArgb(255, 146, 48);
        static readonly Color OrangeFonce = Color.FromArgb(222, 110, 20);
        static readonly Color Gris = Color.FromArgb(96, 100, 112);

        readonly float echelle = 1f;
        readonly Timer horloge = new Timer();
        readonly Stopwatch chrono = Stopwatch.StartNew();
        double debutPage = 0;
        Page page;
        int boil = 0;
        PointF souris = new PointF(-100, -100);
        Image icone;
        Font fTitre, fTexte, fPetit, fBouton, fBulle, fBarre;

        readonly List<Bouton> boutons = new List<Bouton>();
        Case caseBureau, caseLancer;
        bool survolFermer = false;
        bool dejaInstalle = false;

        // installation
        List<Etape> etapes = new List<Etape>();
        int etapeFaite = -1;
        const double Intro = 1.7, DureeEtape = 1.25, Final = 1.8;
        string messageErreur = "";

        // chemins
        readonly string dossierLocal = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "DailyTask");
        string DossierApp { get { return Path.Combine(dossierLocal, "app"); } }
        readonly string dossierDevoirs = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), "Daily Task");
        readonly string bureau = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        readonly string menuDemarrer = Environment.GetFolderPath(Environment.SpecialFolder.Programs);
        const string CleDesinstallation = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\DailyTask";
        const string NomDesinstalleur = "Desinstaller Daily Task.exe";

        public Fenetre(bool desinstaller)
        {
            Text = "Daily Task";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.CenterScreen;
            DoubleBuffered = true;
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
            BackColor = Papier;
            AutoScaleMode = AutoScaleMode.None;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            using (Graphics g = CreateGraphics()) echelle = g.DpiX / 96f;
            ClientSize = new Size((int)Math.Round(W * echelle), (int)Math.Round(H * echelle));

            fTitre = Police(new[] { "Segoe Print", "Comic Sans MS", "Segoe UI" }, 27, FontStyle.Bold);
            fBulle = Police(new[] { "Segoe Print", "Comic Sans MS", "Segoe UI" }, 15, FontStyle.Bold);
            fTexte = Police(new[] { "Segoe UI", "Tahoma" }, 15, FontStyle.Regular);
            fPetit = Police(new[] { "Segoe UI", "Tahoma" }, 13, FontStyle.Regular);
            fBouton = Police(new[] { "Segoe UI Semibold", "Segoe UI", "Tahoma" }, 15, FontStyle.Bold);
            fBarre = Police(new[] { "Segoe UI Semibold", "Segoe UI", "Tahoma" }, 14, FontStyle.Bold);

            Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream("icone.png");
            if (s != null) icone = Image.FromStream(s);

            dejaInstalle = File.Exists(Path.Combine(DossierApp, "index.html"));
            caseBureau = new Case(new RectangleF(292, 292, 300, 26), "Mettre une icône sur le bureau", true);
            caseLancer = new Case(new RectangleF(292, 324, 300, 26), "Lancer Daily Task à la fin", true);

            Aller(desinstaller ? Page.DesinstQuestion : Page.Accueil);

            horloge.Interval = 15;
            horloge.Tick += delegate { Avancer(); Invalidate(); };
            horloge.Start();
        }

        static Font Police(string[] noms, float taillePx, FontStyle style)
        {
            using (InstalledFontCollection installees = new InstalledFontCollection())
            {
                foreach (string nom in noms)
                    foreach (FontFamily f in installees.Families)
                        if (string.Equals(f.Name, nom, StringComparison.OrdinalIgnoreCase))
                        {
                            FontStyle st = f.IsStyleAvailable(style) ? style : FontStyle.Regular;
                            return new Font(f.Name, taillePx, st, GraphicsUnit.Pixel);
                        }
            }
            return new Font(FontFamily.GenericSansSerif, taillePx, style, GraphicsUnit.Pixel);
        }

        protected override CreateParams CreateParams
        {
            get { CreateParams cp = base.CreateParams; cp.ClassStyle |= 0x20000; return cp; }   // ombre portée
        }

        double? tempsForce = null;   // pour les captures d'écran
        double T { get { return tempsForce.HasValue ? tempsForce.Value : chrono.Elapsed.TotalSeconds - debutPage; } }

        void Aller(Page p)
        {
            page = p;
            debutPage = chrono.Elapsed.TotalSeconds;
            boutons.Clear();
            switch (p)
            {
                case Page.Accueil:
                    boutons.Add(new Bouton(new RectangleF(520, 386, 160, 46), dejaInstalle ? "Mettre à jour" : "Installer", true, 61, delegate { Demarrer(); }));
                    boutons.Add(new Bouton(new RectangleF(386, 386, 120, 46), "Annuler", false, 67, delegate { Close(); }));
                    break;
                case Page.Fini:
                    if (caseLancer.Cochee)
                    {
                        Lancer();
                        boutons.Add(new Bouton(new RectangleF(540, 386, 140, 46), "Terminer", true, 71, delegate { Close(); }));
                    }
                    else
                    {
                        boutons.Add(new Bouton(new RectangleF(460, 386, 220, 46), "Ouvrir Daily Task", true, 71, delegate { Lancer(); Close(); }));
                        boutons.Add(new Bouton(new RectangleF(326, 386, 120, 46), "Fermer", false, 73, delegate { Close(); }));
                    }
                    break;
                case Page.Erreur:
                    boutons.Add(new Bouton(new RectangleF(520, 386, 160, 46), "Réessayer", true, 75, delegate { Demarrer(); }));
                    boutons.Add(new Bouton(new RectangleF(386, 386, 120, 46), "Fermer", false, 77, delegate { Close(); }));
                    break;
                case Page.DesinstQuestion:
                    boutons.Add(new Bouton(new RectangleF(500, 386, 180, 46), "Désinstaller", true, 79, delegate { DemarrerDesinstallation(); }));
                    boutons.Add(new Bouton(new RectangleF(366, 386, 120, 46), "Annuler", false, 81, delegate { Close(); }));
                    break;
                case Page.DesinstFini:
                    boutons.Add(new Bouton(new RectangleF(560, 386, 120, 46), "Fermer", true, 83, delegate { Close(); }));
                    break;
            }
        }

        bool Occupe { get { return page == Page.Installation || page == Page.Desinstallation; } }

        // ------------------------------------------------------------ installation
        void Demarrer()
        {
            PreparerEtapes();
            Aller(Page.Installation);
        }

        void PreparerEtapes()
        {
            bool mettreBureau = caseBureau.Cochee;
            etapes = new List<Etape>();
            etapes.Add(new Etape("Coucou ! Je prépare le dossier…", "Préparation du dossier", delegate
            {
                Directory.CreateDirectory(DossierApp);
            }));
            etapes.Add(new Etape("Je copie l'appli…", "Copie de l'application", delegate
            {
                Assembly a = Assembly.GetExecutingAssembly();
                foreach (string nom in a.GetManifestResourceNames())
                {
                    if (!nom.StartsWith("app/")) continue;
                    string cible = Path.Combine(DossierApp, nom.Substring(4));
                    using (Stream src = a.GetManifestResourceStream(nom))
                    using (FileStream dst = File.Create(cible)) src.CopyTo(dst);
                }
            }));
            etapes.Add(new Etape("Je range les 16 thèmes…", "Thèmes, polices et langues", delegate { }));
            etapes.Add(new Etape("Je crée ton dossier de devoirs…", "Dossier Documents\\Daily Task", delegate
            {
                Directory.CreateDirectory(dossierDevoirs);
            }));
            etapes.Add(new Etape(mettreBureau ? "Je pose l'icône sur le bureau…" : "J'ajoute l'appli au menu Démarrer…", "Raccourcis", delegate
            {
                Raccourci(Path.Combine(menuDemarrer, "Daily Task.lnk"));
                string surBureau = Path.Combine(bureau, "Daily Task.lnk");
                if (mettreBureau) Raccourci(surBureau);
                else if (File.Exists(surBureau)) File.Delete(surBureau);
            }));
            etapes.Add(new Etape("Presque fini !", "Enregistrement dans Windows", delegate
            {
                string desinst = Path.Combine(dossierLocal, NomDesinstalleur);
                if (!string.Equals(Path.GetFullPath(Application.ExecutablePath), Path.GetFullPath(desinst), StringComparison.OrdinalIgnoreCase))
                    File.Copy(Application.ExecutablePath, desinst, true);
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(CleDesinstallation))
                {
                    k.SetValue("DisplayName", "Daily Task");
                    k.SetValue("DisplayVersion", "1.0");
                    k.SetValue("Publisher", "Drolixxxou");
                    k.SetValue("DisplayIcon", Path.Combine(DossierApp, "daily-task.ico"));
                    k.SetValue("InstallLocation", dossierLocal);
                    k.SetValue("UninstallString", "\"" + desinst + "\" /uninstall");
                    k.SetValue("URLInfoAbout", "https://github.com/Drolixxxou/daily-task");
                    k.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                    k.SetValue("EstimatedSize", 400, RegistryValueKind.DWord);
                }
            }));
            etapeFaite = -1;
        }

        void Raccourci(string chemin)
        {
            Type t = Type.GetTypeFromProgID("WScript.Shell");
            object shell = Activator.CreateInstance(t);
            object lnk = t.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { chemin });
            Type tl = lnk.GetType();
            string windir = Environment.GetEnvironmentVariable("WINDIR") ?? @"C:\Windows";
            tl.InvokeMember("TargetPath", BindingFlags.SetProperty, null, lnk, new object[] { Path.Combine(windir, @"System32\wscript.exe") });
            tl.InvokeMember("Arguments", BindingFlags.SetProperty, null, lnk, new object[] { "\"" + Path.Combine(DossierApp, "lancer.vbs") + "\"" });
            tl.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, lnk, new object[] { DossierApp });
            tl.InvokeMember("IconLocation", BindingFlags.SetProperty, null, lnk, new object[] { Path.Combine(DossierApp, "daily-task.ico") + ",0" });
            tl.InvokeMember("Description", BindingFlags.SetProperty, null, lnk, new object[] { "Daily Task : tes devoirs" });
            tl.InvokeMember("Save", BindingFlags.InvokeMethod, null, lnk, null);
            Marshal.FinalReleaseComObject(lnk);
            Marshal.FinalReleaseComObject(shell);
        }

        void Lancer()
        {
            if (tempsForce.HasValue) return;
            try
            {
                string windir = Environment.GetEnvironmentVariable("WINDIR") ?? @"C:\Windows";
                Process.Start(Path.Combine(windir, @"System32\wscript.exe"), "\"" + Path.Combine(DossierApp, "lancer.vbs") + "\"");
            }
            catch { }
        }

        // ------------------------------------------------------------ désinstallation
        void DemarrerDesinstallation()
        {
            PreparerDesinstallation();
            Aller(Page.Desinstallation);
        }

        void PreparerDesinstallation()
        {
            etapes = new List<Etape>();
            etapes.Add(new Etape("Bon… j'enlève les icônes.", "Suppression des raccourcis", delegate
            {
                foreach (string d in new[] { bureau, menuDemarrer })
                {
                    string f = Path.Combine(d, "Daily Task.lnk");
                    if (File.Exists(f)) File.Delete(f);
                }
                // rappels en arrière-plan : on enlève le lancement au démarrage de Windows et l'identité des notifications
                try
                {
                    string rappels = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Startup), "Daily Task rappels.lnk");
                    if (File.Exists(rappels)) File.Delete(rappels);
                    Registry.CurrentUser.DeleteSubKeyTree(@"Software\Classes\AppUserModelId\DailyTask.Rappels", false);
                }
                catch { }
            }));
            etapes.Add(new Etape("Je range l'appli…", "Suppression de l'application", delegate
            {
                if (Directory.Exists(DossierApp))
                {
                    try { Directory.Delete(DossierApp, true); } catch { }
                }
                try
                {
                    string profil = Path.Combine(dossierLocal, "profil");
                    if (Directory.Exists(profil)) Directory.Delete(profil, true);
                }
                catch { }
            }));
            etapes.Add(new Etape("Tes devoirs, je les garde !", "Tes devoirs restent dans Documents", delegate
            {
                Registry.CurrentUser.DeleteSubKeyTree(CleDesinstallation, false);
            }));
            etapeFaite = -1;
        }

        void EffacerApresFermeture()
        {
            // le désinstalleur ne peut pas s'effacer lui-même pendant qu'il tourne : on demande à cmd de le faire juste après
            try
            {
                if (!Directory.Exists(dossierLocal)) return;
                ProcessStartInfo psi = new ProcessStartInfo("cmd.exe", "/c ping 127.0.0.1 -n 3 > nul & rmdir /s /q \"" + dossierLocal + "\"");
                psi.CreateNoWindow = true; psi.UseShellExecute = false; psi.WindowStyle = ProcessWindowStyle.Hidden;
                Process.Start(psi);
            }
            catch { }
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (Occupe) { e.Cancel = true; return; }
            if (page == Page.DesinstFini) EffacerApresFermeture();
            base.OnFormClosing(e);
        }

        // ------------------------------------------------------------ déroulement
        double DureeTotale { get { return Intro + etapes.Count * DureeEtape; } }

        void Avancer()
        {
            boil = (int)(chrono.Elapsed.TotalSeconds * 10);
            if (!Occupe) return;
            double t = T;
            int doit = t < Intro ? -1 : Math.Min(etapes.Count - 1, (int)((t - Intro) / DureeEtape));
            while (etapeFaite < doit)
            {
                etapeFaite++;
                try { etapes[etapeFaite].Faire(); }
                catch (Exception ex)
                {
                    messageErreur = ex.Message;
                    Aller(Page.Erreur);
                    return;
                }
            }
            if (t >= DureeTotale + Final)
                Aller(page == Page.Installation ? Page.Fini : Page.DesinstFini);
        }

        double Progression
        {
            get
            {
                double p = (T - Intro) / (etapes.Count * DureeEtape);
                return p < 0 ? 0 : p > 1 ? 1 : p;
            }
        }

        // ------------------------------------------------------------ souris
        PointF Logique(Point p) { return new PointF(p.X / echelle, p.Y / echelle); }
        RectangleF ZoneFermer { get { return new RectangleF(W - 46, 6, 36, 32); } }

        [DllImport("user32.dll")] static extern bool ReleaseCapture();
        [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);

        protected override void OnMouseMove(MouseEventArgs e)
        {
            souris = Logique(e.Location);
            bool main = false;
            foreach (Bouton b in boutons) if (b.R.Contains(souris)) main = true;
            if (page == Page.Accueil && (caseBureau.R.Contains(souris) || caseLancer.R.Contains(souris))) main = true;
            survolFermer = ZoneFermer.Contains(souris) && !Occupe;
            if (survolFermer) main = true;
            Cursor = main ? Cursors.Hand : Cursors.Default;
            base.OnMouseMove(e);
        }

        protected override void OnMouseLeave(EventArgs e) { souris = new PointF(-100, -100); survolFermer = false; base.OnMouseLeave(e); }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            PointF p = Logique(e.Location);
            if (e.Button == MouseButtons.Left && p.Y < 46 && !ZoneFermer.Contains(p))
            {
                ReleaseCapture();
                SendMessage(Handle, 0xA1, (IntPtr)2, IntPtr.Zero);   // déplacer la fenêtre
                return;
            }
            base.OnMouseDown(e);
        }

        protected override void OnMouseClick(MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            PointF p = Logique(e.Location);
            if (ZoneFermer.Contains(p)) { if (!Occupe) Close(); return; }
            if (page == Page.Accueil)
            {
                if (caseBureau.R.Contains(p)) { caseBureau.Cochee = !caseBureau.Cochee; return; }
                if (caseLancer.R.Contains(p)) { caseLancer.Cochee = !caseLancer.Cochee; return; }
            }
            foreach (Bouton b in boutons.ToArray())
                if (b.R.Contains(p)) { b.Clic(); return; }
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
        {
            if (keyData == Keys.Enter && boutons.Count > 0 && !Occupe) { boutons[0].Clic(); return true; }
            if (keyData == Keys.Escape && !Occupe) { Close(); return true; }
            return base.ProcessCmdKey(ref msg, keyData);
        }

        // ------------------------------------------------------------ dessin gribouillé
        double Hash(int i)
        {
            double x = Math.Sin(i * 127.1 + boil * 311.7) * 43758.5453;
            return x - Math.Floor(x);
        }

        void Gribouille(Graphics g, PointF[] pts, float w, int graine, Color c)
        {
            if (pts.Length < 2) return;
            for (int passe = 0; passe < 2; passe++)
            {
                using (Pen pen = new Pen(c, passe == 1 ? w * .62f : w))
                {
                    pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round;
                    double j = (passe == 1 ? 1.6 : 1.1) * (w * .28);
                    PointF[] q = new PointF[pts.Length];
                    for (int i = 0; i < pts.Length; i++)
                        q[i] = new PointF(
                            (float)(pts[i].X + (Hash(graine + i * 7 + passe * 31) - .5) * j),
                            (float)(pts[i].Y + (Hash(graine + i * 13 + passe * 17) - .5) * j));
                    g.DrawLines(pen, q);
                }
            }
        }

        void Cercle(Graphics g, float cx, float cy, float r, float w, int graine, Color c)
        {
            PointF[] pts = new PointF[21];
            for (int i = 0; i <= 20; i++)
            {
                double a = i / 18.0 * 6.283;
                pts[i] = new PointF((float)(cx + Math.Cos(a) * r), (float)(cy + Math.Sin(a) * r));
            }
            Gribouille(g, pts, w, graine, c);
        }

        void Cadre(Graphics g, RectangleF r, float w, int graine, Color c)
        {
            Gribouille(g, new[] {
                new PointF(r.Left, r.Top), new PointF(r.Right, r.Top - 1), new PointF(r.Right + 1, r.Bottom),
                new PointF(r.Left, r.Bottom + 1), new PointF(r.Left, r.Top) }, w, graine, c);
        }

        static Color Alpha(Color c, double a)
        {
            int v = (int)Math.Round(255 * Math.Max(0, Math.Min(1, a)));
            return Color.FromArgb(v, c);
        }

        PointF[] Membre(double ox, double oy, double a1, double a2, double l1, double l2)
        {
            double r1 = a1 * Math.PI / 180, r2 = (a1 + a2) * Math.PI / 180;
            double x1 = ox + Math.Sin(r1) * l1, y1 = oy + Math.Cos(r1) * l1;
            double x2 = x1 + Math.Sin(r2) * l2, y2 = y1 + Math.Cos(r2) * l2;
            return new[] { new PointF((float)ox, (float)oy), new PointF((float)x1, (float)y1), new PointF((float)x2, (float)y2) };
        }

        static PointF[] Quad(PointF p0, PointF q, PointF p2)   // courbe quadratique -> Bézier
        {
            return new[] {
                p0,
                new PointF(p0.X + 2f / 3f * (q.X - p0.X), p0.Y + 2f / 3f * (q.Y - p0.Y)),
                new PointF(p2.X + 2f / 3f * (q.X - p2.X), p2.Y + 2f / 3f * (q.Y - p2.Y)),
                p2 };
        }

        // x, y = sol ; sc = taille ; face = 1 (regarde à droite) ou -1 (à gauche)
        void Bonhomme(Graphics g, double x, double y, double sc, int face, Pose p, double alpha, int graine)
        {
            GraphicsState st = g.Save();
            g.TranslateTransform((float)x, (float)y);
            g.ScaleTransform((float)(sc * face), (float)sc);
            Color c = Alpha(Encre, alpha);
            const float Wd = 4.2f;
            double rad = Math.PI / 180;
            PointF hanche = new PointF(0, -62);
            PointF cou = new PointF((float)(Math.Sin(p.lean * rad) * 46), (float)(-62 - Math.Cos(p.lean * rad) * 46));
            Gribouille(g, new[] { hanche, new PointF((hanche.X + cou.X) / 2, (hanche.Y + cou.Y) / 2), cou }, Wd, graine, c);
            Gribouille(g, Membre(hanche.X, hanche.Y, p.ll1, p.ll2, 32, 32), Wd, graine + 3, c);
            Gribouille(g, Membre(hanche.X, hanche.Y, p.rl1, p.rl2, 32, 32), Wd, graine + 5, c);
            PointF epaule = new PointF(cou.X + (hanche.X - cou.X) * .12f, cou.Y + (hanche.Y - cou.Y) * .12f);
            Gribouille(g, Membre(epaule.X, epaule.Y, p.la1, p.la2, 26, 24), Wd, graine + 7, c);
            Gribouille(g, Membre(epaule.X, epaule.Y, p.ra1, p.ra2, 26, 24), Wd, graine + 9, c);
            float hx = (float)(cou.X + Math.Sin(p.lean * rad) * 16), hy = cou.Y - 16;
            using (SolidBrush fond = new SolidBrush(Alpha(Papier, alpha))) g.FillEllipse(fond, hx - 15, hy - 15, 30, 30);
            Cercle(g, hx, hy, 15, Wd, graine + 11, c);
            float lk = (float)(p.look * .5 + 3);
            using (SolidBrush b = new SolidBrush(c))
            {
                g.FillEllipse(b, hx - 4 + lk - 1.9f, hy - 3 - 1.9f, 3.8f, 3.8f);
                g.FillEllipse(b, hx + 5 + lk - 1.9f, hy - 3 - 1.9f, 3.8f, 3.8f);
            }
            using (Pen pen = new Pen(c, 2.6f))
            {
                pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round;
                if (p.mouth == 2) g.DrawEllipse(pen, hx + 4 - 3.4f, hy + 6 - 3.4f, 6.8f, 6.8f);
                else if (p.mouth == 1)
                {
                    using (GraphicsPath gp = new GraphicsPath())
                    {
                        PointF[] b = Quad(new PointF(hx - 3, hy + 3), new PointF(hx + 4, hy + 12), new PointF(hx + 11, hy + 3));
                        gp.AddBezier(b[0], b[1], b[2], b[3]);
                        gp.CloseFigure();
                        g.DrawPath(pen, gp);
                    }
                }
                else if (p.mouth == 3)
                {
                    PointF[] b = Quad(new PointF(hx - 2, hy + 8), new PointF(hx + 4, hy + 3), new PointF(hx + 10, hy + 8));
                    g.DrawBezier(pen, b[0], b[1], b[2], b[3]);
                }
                else
                {
                    PointF[] b = Quad(new PointF(hx - 2, hy + 5), new PointF(hx + 4, hy + 9), new PointF(hx + 10, hy + 5));
                    g.DrawBezier(pen, b[0], b[1], b[2], b[3]);
                }
            }
            g.Restore(st);
        }

        static GraphicsPath Arrondi(RectangleF r, float rayon)
        {
            GraphicsPath gp = new GraphicsPath();
            float d = rayon * 2;
            gp.AddArc(r.X, r.Y, d, d, 180, 90);
            gp.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            gp.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            gp.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            gp.CloseFigure();
            return gp;
        }

        void Bulle(Graphics g, double x, double y, string texte, double alpha)
        {
            if (alpha <= 0) return;
            SizeF m = g.MeasureString(texte, fBulle);
            float w = m.Width + 22, h = 38;
            float bx = (float)x - w / 2;
            if (bx < 8) bx = 8;
            if (bx + w > W - 8) bx = W - 8 - w;
            RectangleF r = new RectangleF(bx, (float)y - h, w, h);
            Color c = Alpha(Encre, alpha);
            using (GraphicsPath gp = Arrondi(r, 14))
            using (SolidBrush fond = new SolidBrush(Alpha(Papier, alpha)))
            using (Pen pen = new Pen(c, 2.5f))
            {
                g.FillPath(fond, gp);
                g.DrawPath(pen, gp);
                PointF[] queue = { new PointF((float)x - 7, (float)y - 1.5f), new PointF((float)x, (float)y + 10), new PointF((float)x + 7, (float)y - 1.5f) };
                g.FillPolygon(fond, queue);
                pen.LineJoin = LineJoin.Round;
                g.DrawLines(pen, queue);
            }
            using (SolidBrush b = new SolidBrush(c))
            using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                g.DrawString(texte, fBulle, b, new RectangleF(r.X, r.Y + 1, r.Width, r.Height), sf);
        }

        static double Fondu(double t, double a, double b) { return Math.Max(0, Math.Min(1, Math.Min((t - a) * 5, (b - t) * 5))); }
        static double Lisse(double t) { if (t < 0) return 0; if (t > 1) return 1; return t < .5 ? 2 * t * t : 1 - Math.Pow(-2 * t + 2, 2) / 2; }

        // ------------------------------------------------------------ peinture
        protected override void OnPaint(PaintEventArgs e) { Peindre(e.Graphics, echelle); }

        void Peindre(Graphics g, float sc)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            g.ScaleTransform(sc, sc);

            DessinerPapier(g);
            DessinerBarreDuHaut(g);

            switch (page)
            {
                case Page.Accueil: DessinerAccueil(g); break;
                case Page.Installation:
                case Page.Desinstallation: DessinerProgression(g); break;
                case Page.Fini: DessinerFini(g); break;
                case Page.Erreur: DessinerErreur(g); break;
                case Page.DesinstQuestion: DessinerDesinstQuestion(g); break;
                case Page.DesinstFini: DessinerDesinstFini(g); break;
            }
            foreach (Bouton b in boutons) DessinerBouton(g, b);

            using (Pen bord = new Pen(Color.FromArgb(60, Encre), 1f)) g.DrawRectangle(bord, 0.5f, 0.5f, W - 1, H - 1);
        }

        void DessinerPapier(Graphics g)
        {
            g.Clear(Papier);
            using (Pen p = new Pen(Ligne, 1.2f))
                for (float y = 78; y < H - 8; y += 30) g.DrawLine(p, 0, y, W, y);
            using (Pen p = new Pen(Marge, 1.4f)) g.DrawLine(p, 34, 46, 34, H);
        }

        void DessinerBarreDuHaut(Graphics g)
        {
            if (icone != null) g.DrawImage(icone, new RectangleF(12, 7, 32, 32));
            using (SolidBrush b = new SolidBrush(Encre))
                g.DrawString(page == Page.DesinstQuestion || page == Page.Desinstallation || page == Page.DesinstFini ? "Daily Task — Désinstallation" : "Daily Task — Installation", fBouton, b, 50, 13);
            Gribouille(g, new[] { new PointF(0, 46), new PointF(W * .5f, 45), new PointF(W, 46.5f) }, 2.6f, 5, Encre);
            if (!Occupe)
            {
                RectangleF z = ZoneFermer;
                if (survolFermer) using (SolidBrush b = new SolidBrush(Color.FromArgb(255, 232, 225))) using (GraphicsPath gp = Arrondi(z, 8)) g.FillPath(b, gp);
                float cx = z.X + z.Width / 2, cy = z.Y + z.Height / 2;
                Color c = survolFermer ? OrangeFonce : Encre;
                Gribouille(g, new[] { new PointF(cx - 7, cy - 7), new PointF(cx + 7, cy + 7) }, 2.6f, 11, c);
                Gribouille(g, new[] { new PointF(cx + 7, cy - 7), new PointF(cx - 7, cy + 7) }, 2.6f, 13, c);
            }
        }

        void DessinerImage(Graphics g, RectangleF r)
        {
            using (SolidBrush b = new SolidBrush(Papier)) g.FillRectangle(b, r);
            if (icone != null)
            {
                RectangleF dedans = new RectangleF(r.X + 8, r.Y + 8, r.Width - 16, r.Height - 16);
                g.DrawImage(icone, dedans);
            }
            Cadre(g, r, 3.4f, 21, Encre);
        }

        void DessinerBouton(Graphics g, Bouton b)
        {
            bool survol = b.R.Contains(souris);
            RectangleF r = b.R;
            using (GraphicsPath gp = Arrondi(r, 12))
            {
                if (b.Principal)
                {
                    using (SolidBrush f = new SolidBrush(survol ? Orange : Encre)) g.FillPath(f, gp);
                }
                else
                {
                    using (SolidBrush f = new SolidBrush(survol ? Color.FromArgb(244, 245, 248) : Papier)) g.FillPath(f, gp);
                }
            }
            if (!b.Principal) Cadre(g, new RectangleF(r.X + 3, r.Y + 3, r.Width - 6, r.Height - 6), 2.4f, b.Graine, Encre);
            using (SolidBrush t = new SolidBrush(b.Principal ? (survol ? Encre : Color.White) : Encre))
            using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                g.DrawString(b.Texte, fBouton, t, r, sf);
        }

        void DessinerCase(Graphics g, Case c, int graine)
        {
            bool survol = c.R.Contains(souris);
            RectangleF k = new RectangleF(c.R.X + 2, c.R.Y + 3, 20, 20);
            if (c.Cochee) using (SolidBrush b = new SolidBrush(Color.FromArgb(255, 236, 214))) g.FillRectangle(b, k);
            Cadre(g, k, 2.6f, graine, survol ? OrangeFonce : Encre);
            if (c.Cochee)
                Gribouille(g, new[] { new PointF(k.X + 4, k.Y + 10), new PointF(k.X + 9, k.Y + 15), new PointF(k.X + 18, k.Y + 2) }, 3.2f, graine + 2, Encre);
            using (SolidBrush b = new SolidBrush(Encre)) g.DrawString(c.Texte, fTexte, b, c.R.X + 32, c.R.Y + 3);
        }

        void Texte(Graphics g, string t, Font f, Color c, float x, float y)
        {
            using (SolidBrush b = new SolidBrush(c)) g.DrawString(t, f, b, x, y);
        }

        void DessinerAccueil(Graphics g)
        {
            double t = T;
            DessinerImage(g, new RectangleF(60, 66, 170, 170));
            Texte(g, dejaInstalle ? "Mise à jour" : "Bienvenue !", fTitre, Encre, 284, 66);
            Texte(g, "Daily Task : tes devoirs, sur une seule page.", fTexte, Encre, 288, 120);
            Texte(g, "•  Une icône sur le bureau et dans le menu Démarrer", fPetit, Gris, 292, 160);
            Texte(g, "•  Pas besoin des droits administrateur", fPetit, Gris, 292, 184);
            Texte(g, "•  Tes devoirs restent dans Documents\\Daily Task", fPetit, Gris, 292, 208);
            Gribouille(g, new[] { new PointF(290, 254), new PointF(470, 252), new PointF(660, 255) }, 1.8f, 31, Color.FromArgb(70, Encre));
            DessinerCase(g, caseBureau, 41);
            DessinerCase(g, caseLancer, 51);

            // le bonhomme arrive, fait coucou, puis montre le bouton de temps en temps
            double sol = 438, arret = 150, x;
            Pose p;
            string bulle = null; double ba = 0;
            if (t < 2.2) { x = -40 + (arret + 40) * (t / 2.2); p = Pose.Marche(t * 9); }
            else
            {
                x = arret;
                double c = t - 2.2;
                if (c < 2.4) { p = Pose.Melange(new Pose(), Pose.Coucou(t), Lisse(c * 4)); bulle = "Coucou !"; ba = Fondu(c, .2, 2.3); }
                else
                {
                    double cycle = (c - 2.4) % 7.0;
                    if (cycle > 3.5 && cycle < 6.3)
                    {
                        p = Pose.Melange(Pose.Repos(t), Pose.Montre(t), Lisse((cycle - 3.5) * 4) * Lisse((6.3 - cycle) * 4));
                        bulle = dejaInstalle ? "Clique sur Mettre à jour !" : "Clique sur Installer !"; ba = Fondu(cycle, 3.7, 6.2);
                    }
                    else p = Pose.Repos(t);
                }
            }
            Bonhomme(g, x, sol, .95, 1, p, 1, 3);
            if (bulle != null) Bulle(g, x + 30, sol - 158, bulle, ba);
        }

        void DessinerProgression(Graphics g)
        {
            bool inst = page == Page.Installation;
            double t = T, prog = Progression;
            Texte(g, inst ? (dejaInstalle ? "Mise à jour…" : "Installation…") : "Désinstallation…", fTitre, Encre, 60, 60);
            Texte(g, inst ? "Le bonhomme s'occupe de tout, tu n'as rien à faire." : "Tes devoirs dans Documents\\Daily Task ne seront pas touchés.", fTexte, Gris, 64, 110);

            RectangleF barre = new RectangleF(70, 330, 580, 42);
            // remplissage
            float plein = (float)(barre.Width * (inst ? prog : 1 - prog));
            if (plein > 1)
            {
                RectangleF f = new RectangleF(barre.X, barre.Y, plein, barre.Height);
                using (SolidBrush b = new SolidBrush(Orange)) g.FillRectangle(b, f);
                Region ancienne = g.Clip;
                g.SetClip(f);
                using (Pen hach = new Pen(Color.FromArgb(70, OrangeFonce), 3f))
                {
                    float decal = (float)((t * 40) % 16);
                    for (float hx = barre.X - 60 + decal; hx < barre.Right + 60; hx += 16)
                        g.DrawLine(hach, hx, barre.Bottom + 4, hx + 34, barre.Y - 4);
                }
                g.Clip = ancienne;
            }
            Cadre(g, barre, 3.6f, 91, Encre);

            int pct = (int)Math.Round(prog * 100);
            using (SolidBrush b = new SolidBrush(Encre))
            using (StringFormat sf = new StringFormat { Alignment = StringAlignment.Far })
                g.DrawString(pct + " %", fBarre, b, new RectangleF(barre.Right - 120, barre.Bottom + 12, 120, 24), sf);
            int idx = t < Intro ? -1 : Math.Min(etapes.Count - 1, (int)((t - Intro) / DureeEtape));
            string statut = idx < 0 ? (inst ? "On y va…" : "C'est parti…") : (t >= DureeTotale ? (inst ? "Terminé !" : "Désinstallé") : etapes[idx].Statut);
            Texte(g, statut, fPetit, Gris, barre.X, barre.Bottom + 14);

            // le bonhomme marche sur la barre en suivant la progression
            double sol = barre.Y - 1;
            double x, ph;
            int face;
            Pose p;
            string bulle;
            double ba;
            if (inst)
            {
                x = barre.X + 18 + (barre.Width - 36) * prog;
                face = 1;
            }
            else
            {
                x = barre.X + 18 + (barre.Width - 36) * (1 - prog);
                face = -1;
            }
            ph = x * .085;
            if (t < Intro)
            {
                p = Pose.Melange(new Pose(), Pose.Coucou(t), Lisse(t * 4));
                bulle = inst ? "Coucou ! On y va ?" : "Tu t'en vas ?";
                if (!inst) p.mouth = 3;
                ba = Fondu(t, .15, Intro - .05);
            }
            else if (t < DureeTotale)
            {
                p = Pose.Marche(ph);
                double dansEtape = (t - Intro) % DureeEtape;
                if (dansEtape > DureeEtape * .55) { Pose parle = Pose.Marche(ph); parle.mouth = ((int)(t * 7)) % 2 == 0 ? 2 : 0; p = parle; }
                bulle = etapes[Math.Max(0, idx)].Bulle;
                ba = Fondu(dansEtape, .05, DureeEtape - .02);
                if (idx == 0) ba = Math.Max(ba, Fondu(t - Intro, 0, DureeEtape - .02));
            }
            else
            {
                double c = t - DureeTotale;
                if (inst) { p = Pose.Yes(t); bulle = "Yes, good !"; }
                else { p = Pose.Coucou(t); p.mouth = 0; bulle = "Au revoir !"; }
                ba = Fondu(c, .05, Final + 1);
                face = 1;
            }
            Bonhomme(g, x, sol, .85, face, p, 1, 7);
            Bulle(g, x + 8, sol - 152, bulle, ba);
        }

        void DessinerFini(Graphics g)
        {
            double t = T;
            DessinerImage(g, new RectangleF(60, 66, 170, 170));
            Texte(g, dejaInstalle ? "C'est à jour !" : "C'est installé !", fTitre, Encre, 284, 66);
            Texte(g, caseLancer.Cochee ? "Daily Task s'ouvre, il est prêt." : "Daily Task est prêt.", fTexte, Encre, 288, 120);
            Texte(g, caseBureau.Cochee ? "•  Icône « Daily Task » sur le bureau et dans le menu Démarrer" : "•  « Daily Task » est dans le menu Démarrer", fPetit, Gris, 292, 160);
            Texte(g, "•  Tes devoirs : Documents\\Daily Task\\devoirs.json", fPetit, Gris, 292, 184);
            Texte(g, "•  Pour l'enlever : Paramètres → Applications", fPetit, Gris, 292, 208);

            double sol = 438, x = 150;
            Pose p; string bulle = null; double ba = 0; double saut = 0;
            if (t < 3.2) { p = Pose.Victoire(t); saut = Math.Abs(Math.Sin(t * 7)) * 22; bulle = "Tout est fait !"; ba = Fondu(t, .2, 3.1); }
            else
            {
                double cycle = (t - 3.2) % 6.0;
                if (cycle > 3 && cycle < 5.2) { p = Pose.Melange(Pose.Repos(t), Pose.Coucou(t), Lisse((cycle - 3) * 4) * Lisse((5.2 - cycle) * 4)); bulle = "Bon travail !"; ba = Fondu(cycle, 3.2, 5.1); }
                else p = Pose.Repos(t);
            }
            Bonhomme(g, x, sol - saut, .95, 1, p, 1, 9);
            if (bulle != null) Bulle(g, x + 30, sol - saut - 158, bulle, ba);

        }

        void DessinerErreur(Graphics g)
        {
            double t = T;
            Texte(g, "Oups…", fTitre, Encre, 60, 66);
            Texte(g, "L'installation n'a pas pu se terminer :", fTexte, Encre, 64, 120);
            using (SolidBrush b = new SolidBrush(OrangeFonce))
                g.DrawString(messageErreur, fPetit, b, new RectangleF(64, 150, 600, 90));
            Texte(g, "Ferme Daily Task s'il est ouvert, puis clique sur Réessayer.", fPetit, Gris, 64, 246);
            Pose p = Pose.Repos(t); p.mouth = 3; p.ra1 = -40; p.ra2 = -100;
            Bonhomme(g, 150, 438, .95, 1, p, 1, 13);
            Bulle(g, 180, 280, "Aïe…", Fondu(t, .2, 99));
        }

        void DessinerDesinstQuestion(Graphics g)
        {
            double t = T;
            DessinerImage(g, new RectangleF(60, 66, 170, 170));
            Texte(g, "Désinstaller ?", fTitre, Encre, 284, 66);
            Texte(g, "Daily Task va être enlevé de cet ordinateur.", fTexte, Encre, 288, 120);
            Texte(g, "•  Les icônes du bureau et du menu Démarrer partent", fPetit, Gris, 292, 160);
            Texte(g, "•  Tes devoirs restent dans Documents\\Daily Task", fPetit, Gris, 292, 184);
            Pose p = Pose.Repos(t); p.mouth = 3;
            Bonhomme(g, 150, 438, .95, 1, p, 1, 15);
            Bulle(g, 180, 280, "Tu es sûr ?", Fondu(t, .4, 99));
        }

        void DessinerDesinstFini(Graphics g)
        {
            double t = T;
            DessinerImage(g, new RectangleF(60, 66, 170, 170));
            Texte(g, "C'est fait.", fTitre, Encre, 284, 66);
            Texte(g, "Daily Task a été désinstallé.", fTexte, Encre, 288, 120);
            Texte(g, "Tes devoirs sont toujours dans Documents\\Daily Task.", fPetit, Gris, 292, 160);
            double x = 150 + Math.Max(0, t - 2.5) * 70;
            Pose p = t < 2.5 ? Pose.Coucou(t) : Pose.Marche(t * 9);
            double a = 1 - Lisse((x - 260) / 120);
            if (a > 0) Bonhomme(g, x, 438, .95, 1, p, a, 17);
            if (t < 2.5) Bulle(g, x + 30, 280, "À bientôt !", Fondu(t, .2, 2.4));
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Activate();
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            horloge.Stop();
            base.OnFormClosed(e);
        }

        protected override void OnPaintBackground(PaintEventArgs e) { }

        // ------------------------------------------------------------ captures (vérification pendant la fabrication)
        void PrendreCapture(string dossier, string nom, Page p, double t)
        {
            tempsForce = t;
            Aller(p);
            boil = (int)(t * 10);
            using (Bitmap bmp = new Bitmap((int)(W * 1.5f), (int)(H * 1.5f)))
            {
                using (Graphics g = Graphics.FromImage(bmp)) Peindre(g, 1.5f);
                bmp.Save(Path.Combine(dossier, nom + ".png"), System.Drawing.Imaging.ImageFormat.Png);
            }
        }

        public int Tester(bool desinst)
        {
            tempsForce = 0;
            if (desinst) PreparerDesinstallation(); else PreparerEtapes();
            foreach (Etape e in etapes)
            {
                try { e.Faire(); Console.WriteLine("OK : " + e.Statut); }
                catch (Exception ex) { Console.WriteLine("ERREUR : " + e.Statut + " : " + ex); return 1; }
            }
            return 0;
        }

        public void Captures(string dossier)
        {
            Directory.CreateDirectory(dossier);
            dejaInstalle = false;
            PrendreCapture(dossier, "1-accueil-arrivee", Page.Accueil, 1.2);
            PrendreCapture(dossier, "2-accueil-coucou", Page.Accueil, 3.4);
            souris = new PointF(600, 409);
            PrendreCapture(dossier, "3-accueil-montre-survol", Page.Accueil, 9.2);
            souris = new PointF(-100, -100);
            PreparerEtapes();
            PrendreCapture(dossier, "4-installation-debut", Page.Installation, 0.9);
            PrendreCapture(dossier, "5-installation-30", Page.Installation, Intro + 2.2);
            PrendreCapture(dossier, "6-installation-70", Page.Installation, Intro + 5.3);
            PrendreCapture(dossier, "7-installation-yes", Page.Installation, DureeTotale + 0.7);
            PrendreCapture(dossier, "8-fini", Page.Fini, 1.0);
            messageErreur = "Accès refusé au chemin « C:\\Users\\exemple\\AppData\\Local\\DailyTask\\app\\index.html ».";
            PrendreCapture(dossier, "9-erreur", Page.Erreur, 1.0);
            PrendreCapture(dossier, "10-desinstaller", Page.DesinstQuestion, 1.0);
            PreparerDesinstallation();
            PrendreCapture(dossier, "11-desinstallation", Page.Desinstallation, Intro + 1.6);
            PrendreCapture(dossier, "12-desinstalle", Page.DesinstFini, 1.0);
        }
    }
}
