# Windows PowerShell 5.1 - run before elevating the optimizer.
param([switch]$Manual)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$files=@('Optimizer.ps1','DriverAudit.ps1','Lancer.cmd','Updater.ps1','LISEZMOI.txt','version.txt')
$stage=Join-Path ([IO.Path]::GetTempPath()) ('ShadowUpdate-'+[guid]::NewGuid())
$backup=Join-Path $root 'previous-version'
try {
 [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
 $local=[version](Get-Content (Join-Path $root 'version.txt') -Raw).Trim()
 $release=Invoke-RestMethod 'https://api.github.com/repos/shadowkiller291/ShadowPCOptimizer/releases/latest' -Headers @{'User-Agent'='ShadowPCOptimizer'} -TimeoutSec 15
 $remote=[version]($release.tag_name.TrimStart('v'))
 if($remote -le $local){if($Manual){Write-Host 'Deja a jour.'};return}
 $zip=@($release.assets | Where-Object name -eq 'ShadowPCOptimizer.zip')
 $hash=@($release.assets | Where-Object name -eq 'SHA256.txt')
 if($zip.Count -ne 1 -or $hash.Count -ne 1){throw 'Publication incomplete.'}
 New-Item -ItemType Directory -Path $stage | Out-Null
 foreach($asset in @($zip[0],$hash[0])){
  $url=[uri]$asset.browser_download_url
  if($url.Scheme -ne 'https' -or $url.Host -ne 'github.com' -or -not $url.AbsolutePath.StartsWith('/shadowkiller291/ShadowPCOptimizer/releases/download/')){throw 'URL invalide.'}
  Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile (Join-Path $stage $asset.name) -TimeoutSec 60
 }
 $expected=(Get-Content (Join-Path $stage 'SHA256.txt') -Raw).Trim()
 if($expected -notmatch '^[a-fA-F0-9]{64}$' -or (Get-FileHash (Join-Path $stage 'ShadowPCOptimizer.zip')).Hash -ne $expected){throw 'SHA256 incorrect.'}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $archive=[IO.Compression.ZipFile]::OpenRead((Join-Path $stage 'ShadowPCOptimizer.zip'))
 try {
  if($archive.Entries.Count -ne $files.Count){throw 'Contenu inattendu.'}
  foreach($name in $files){
   $entries=@($archive.Entries | Where-Object FullName -ceq $name)
   if($entries.Count -ne 1 -or $entries[0].Length -gt 5MB){throw 'Archive invalide.'}
   [IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0],(Join-Path $stage $name))
  }
 } finally {$archive.Dispose()}
 if([version](Get-Content (Join-Path $stage 'version.txt') -Raw).Trim() -ne $remote){throw 'Version incoherente.'}
 foreach($name in $files | Where-Object {$_ -like '*.ps1'}){
  $tokens=$null;$errors=$null
  [void][Management.Automation.Language.Parser]::ParseFile((Join-Path $stage $name),[ref]$tokens,[ref]$errors)
  if($errors.Count){throw "Syntaxe invalide : $name"}
 }
 Add-Type -AssemblyName System.Windows.Forms
 if([Windows.Forms.MessageBox]::Show("Installer la version $remote ? Les scripts seront executes avec les droits administrateur lors du lancement.",'Shadow PC Optimizer','YesNo','Question') -ne 'Yes'){return}
 New-Item -ItemType Directory -Force -Path $backup | Out-Null
 foreach($name in $files){Copy-Item -LiteralPath (Join-Path $root $name) -Destination (Join-Path $backup $name) -Force}
 try {foreach($name in $files){Copy-Item -LiteralPath (Join-Path $stage $name) -Destination (Join-Path $root $name) -Force}}
 catch {foreach($name in $files){Copy-Item -LiteralPath (Join-Path $backup $name) -Destination (Join-Path $root $name) -Force};throw}
 Write-Host "Version $remote installee."
} catch {Write-Warning "Mise a jour ignoree : $_"} finally {if(Test-Path $stage){Remove-Item -LiteralPath $stage -Recurse -Force}}
