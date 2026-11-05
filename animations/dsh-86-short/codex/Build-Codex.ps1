[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$argsList=@('/nologo','/target:winexe','/platform:x64','/optimize+','/reference:System.dll','/reference:System.Core.dll','/reference:System.Drawing.dll','/reference:System.Windows.Forms.dll','/reference:System.Web.Extensions.dll',('/reference:'+(Join-Path $root 'Microsoft.Web.WebView2.Core.dll')),('/reference:'+(Join-Path $root 'Microsoft.Web.WebView2.WinForms.dll')),('/win32icon:'+(Join-Path $root 'assets\codex.ico')),('/out:'+(Join-Path $root 'CodexBootSuite.exe')),(Join-Path $root 'CodexBootSuite.cs'))
& $compiler @argsList
if($LASTEXITCODE -ne 0){throw 'Codex Boot Suite compilation failed.'}
Write-Output ('Built: '+(Join-Path $root 'CodexBootSuite.exe'))