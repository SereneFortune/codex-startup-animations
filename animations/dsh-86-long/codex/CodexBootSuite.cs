using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
[assembly:System.Reflection.AssemblyTitle("Codex Boot Suite")]
[assembly:System.Reflection.AssemblyDescription("Codex adaptation of dsh-boot-suite by Shen Honghong and LeeRolling")]
[assembly:System.Reflection.AssemblyVersion("1.0.0.0")]
namespace CodexSuite {
 public sealed class Settings { public string ClientLauncherScript {get;set;} }
 public static class Native {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int command);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  public static IntPtr FindClient() {
   foreach(string name in new[]{"ChatGPT","Codex"}) foreach(Process p in Process.GetProcessesByName(name)) {
    try { if(p.MainModule.FileName.IndexOf("OpenAI.Codex_",StringComparison.OrdinalIgnoreCase)>=0&&p.MainWindowHandle!=IntPtr.Zero&&IsWindowVisible(p.MainWindowHandle)&&p.Responding)return p.MainWindowHandle; }
    catch {} finally {p.Dispose();}
   }
   return IntPtr.Zero;
  }
 }
 public sealed class SuiteWindow:Form {
  readonly string root;
  readonly Settings settings;
  readonly bool preview,inspect,autoPlay;
  readonly WebView2 browser=new WebView2();
  readonly System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();
  readonly Stopwatch elapsed=Stopwatch.StartNew();
  readonly Label fallback=new Label();
  public int ExitCode {get;private set;}
  Process activation;
  bool pageReady,clientReady,animationDone,closing,exitReported;
  public SuiteWindow(string directory,Settings cfg,bool previewMode,bool inspector,bool automatic) {
   root=directory;settings=cfg;preview=previewMode;inspect=inspector;autoPlay=automatic;
   Text="Codex Boot Suite";FormBorderStyle=FormBorderStyle.None;StartPosition=FormStartPosition.Manual;
   Bounds=Screen.FromPoint(Cursor.Position).Bounds;TopMost=true;BackColor=Color.FromArgb(12,13,15);
   Icon=new Icon(Path.Combine(root,"assets","codex.ico"));KeyPreview=true;
   fallback.Dock=DockStyle.Fill;fallback.ForeColor=Color.White;fallback.BackColor=BackColor;
   fallback.Font=new Font("Segoe UI",16);fallback.TextAlign=ContentAlignment.MiddleCenter;fallback.Text="正在启动 Codex…\nEsc 跳过";
   Controls.Add(fallback);browser.Dock=DockStyle.Fill;browser.DefaultBackgroundColor=BackColor;Controls.Add(browser);
   timer.Interval=250;timer.Tick+=Tick;Shown+=OnShown;
   FormClosing+=delegate(object sender,FormClosingEventArgs e) {if(!closing){e.Cancel=true;Skip();}};
   FormClosed+=delegate {timer.Stop();timer.Dispose();browser.Dispose();if(activation!=null)activation.Dispose();};
  }
  protected override bool ProcessCmdKey(ref Message message,Keys key) {
   if(key==Keys.Escape) {Skip();return true;}return base.ProcessCmdKey(ref message,key);
  }
  void Log(string text) {Entry.Log(root,text);}
  async void OnShown(object sender,EventArgs args) {
   timer.Start();
   try {
    if(preview)clientReady=true;
    else {
     string script=settings.ClientLauncherScript;
     if(String.IsNullOrWhiteSpace(script)||script.IndexOf('"')>=0||!File.Exists(script))throw new FileNotFoundException("Codex enhanced launcher is missing.");
     string shell=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System),"WindowsPowerShell","v1.0","powershell.exe");
     activation=Process.Start(new ProcessStartInfo(shell,"-NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+script+"\" -Restart -SkipAnimation") {UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden,WorkingDirectory=Path.GetDirectoryName(script)});
     Log("enhanced-client-launch-requested");
    }
    string flags="--autoplay-policy=no-user-gesture-required";
    if(inspect)flags+=" --remote-debugging-address=127.0.0.1 --remote-debugging-port=9335";
    var env=await CoreWebView2Environment.CreateAsync(null,Path.Combine(root,".local","WebView2"),new CoreWebView2EnvironmentOptions(flags));
    if(IsDisposed)return;
    await browser.EnsureCoreWebView2Async(env);
    if(IsDisposed)return;
    var core=browser.CoreWebView2;
    core.Settings.AreDefaultContextMenusEnabled=false;core.Settings.AreDevToolsEnabled=inspect;core.Settings.IsStatusBarEnabled=false;
    core.SetVirtualHostNameToFolderMapping("codex-boot.local",Path.GetDirectoryName(root),CoreWebView2HostResourceAccessKind.DenyCors);
    core.NavigationStarting+=delegate(object s,CoreWebView2NavigationStartingEventArgs e) {if(!e.Uri.StartsWith("https://codex-boot.local/",StringComparison.OrdinalIgnoreCase))e.Cancel=true;};
    core.NewWindowRequested+=delegate(object s,CoreWebView2NewWindowRequestedEventArgs e) {e.Handled=true;};
    core.WebMessageReceived+=MessageReceived;
    core.NavigationCompleted+=delegate(object s,CoreWebView2NavigationCompletedEventArgs e) {Log("page-navigation="+e.IsSuccess);if(e.IsSuccess){fallback.Visible=false;browser.Visible=true;browser.BringToFront();Log("animation-surface-visible");}if(!e.IsSuccess){ExitCode=1;browser.Visible=false;fallback.Text="动画页面加载失败，正在进入 Codex…";animationDone=true;}};
    browser.Source=new Uri("https://codex-boot.local/codex/index.html"+(autoPlay?"?auto=1":""));
    Log("suite-started preview="+preview);
   } catch(Exception error) {ExitCode=1;Log("suite-error: "+error.Message);browser.Visible=false;fallback.Text="动画加载失败，正在进入 Codex…\nEsc 关闭";animationDone=true;if(preview)Finish();}
  }
  void MessageReceived(object sender,CoreWebView2WebMessageReceivedEventArgs args) {
   if(!args.Source.StartsWith("https://codex-boot.local/",StringComparison.OrdinalIgnoreCase))return;
   string message;
   try {message=args.TryGetWebMessageAsString();}catch{return;}
   if(message=="page-ready") {pageReady=true;Log("page-ready");SendStatus();}
   else if(message=="animation-complete") {animationDone=true;Log("animation-complete");TryFinish();}
   else if(message=="skip")Skip();
   else if(message.StartsWith("phase:")&&message.Length<160)Log(message);
  }
  void SendStatus() {
   if(!pageReady||browser.CoreWebView2==null)return;
   string message=clientReady?"Codex 与使用徽章已就绪":"正在启动 Codex 与使用徽章…";
   browser.CoreWebView2.PostWebMessageAsJson(new JavaScriptSerializer().Serialize(new {type="client-status",ready=clientReady,message=message}));
  }
  void Skip() {
   if(animationDone){Finish();return;}
   animationDone=true;Log("animation-skipped");SendStatus();TryFinish();
  }
  void Tick(object sender,EventArgs args) {
   if(closing)return;
   if(!clientReady&&activation!=null&&activation.HasExited) {
    if(!exitReported){exitReported=true;Log("enhanced-client-exit="+activation.ExitCode);}
    if(activation.ExitCode==0&&Native.FindClient()!=IntPtr.Zero){clientReady=true;SendStatus();}
    else if(activation.ExitCode!=0){ExitCode=1;fallback.Text="使用徽章未能加载。请检查增强启动日志。\nEsc 进入 Codex";animationDone=true;Log("client-start-failed");Finish();return;}
   }
   if(elapsed.Elapsed.TotalSeconds>100){ExitCode=1;Log("suite-timeout");Finish();return;}
   TryFinish();
  }
  void TryFinish(){if(animationDone&&clientReady)Finish();}
  void Finish() {
   if(closing)return;closing=true;
   if(!preview){IntPtr client=Native.FindClient();if(client!=IntPtr.Zero){Native.ShowWindow(client,9);Native.ShowWindow(client,3);Native.SetForegroundWindow(client);Log("handed-off-to-real-window");}else Log("closed-without-window");}
   Close();
  }
 }
 public static class Entry {
  public static void Log(string root,string text){try{Directory.CreateDirectory(Path.Combine(root,"logs"));File.AppendAllText(Path.Combine(root,"logs","launcher.log"),DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss")+" "+text+Environment.NewLine);}catch{}}
  static Settings ReadSettings(string root){return new JavaScriptSerializer().Deserialize<Settings>(File.ReadAllText(Path.Combine(Path.GetDirectoryName(root),"launcher.json")));}
  [STAThread] public static int Main(string[] args) {
   string root=AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\','/');
   try {
    Settings settings=ReadSettings(root);
    if(args.Contains("--self-test")) {
     foreach(string path in new[]{"index.html","boot.js","boot.css","splash-codex.js","assets/logo.png","assets/codex.ico","Microsoft.Web.WebView2.Core.dll","Microsoft.Web.WebView2.WinForms.dll","WebView2Loader.dll"})if(!File.Exists(Path.Combine(root,path)))throw new FileNotFoundException("Missing runtime file: "+path);
     if(!File.Exists(settings.ClientLauncherScript))throw new FileNotFoundException("Missing enhanced client launcher.");
     return 0;
    }
    using(Mutex playing=new Mutex(false,"Local\\DragonCodexBoot")) {
     bool owns=false;
     if(!args.Contains("--owned-playback")){try{owns=playing.WaitOne(0);}catch(AbandonedMutexException){owns=true;}if(!owns)return 0;}
     try {Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);using(SuiteWindow window=new SuiteWindow(root,settings,args.Contains("--preview"),args.Contains("--inspect"),!args.Contains("--interactive"))) {Application.Run(window);return window.ExitCode;}}
     finally {if(owns)playing.ReleaseMutex();}
    }
   }catch(Exception error){Log(root,"fatal: "+error);if(!args.Contains("--self-test"))MessageBox.Show(error.Message,"Codex 启动动画");return 1;}
  }
 }
}