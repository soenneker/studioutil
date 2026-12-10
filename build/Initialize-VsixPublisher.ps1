param(
    [Parameter(Mandatory)][string]$Publisher,
    [Parameter(Mandatory)][string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$bin = Split-Path $Publisher
$lib = Join-Path $bin 'lib'
$identityVersion = [Reflection.AssemblyName]::GetAssemblyName((Join-Path $lib 'Microsoft.Identity.Client.dll')).Version
[xml]$config = Get-Content -Raw -LiteralPath "$Publisher.config"
$namespace = 'urn:schemas-microsoft-com:asm.v1'
$bindings = $config.GetElementsByTagName('assemblyBinding', $namespace)
$identity = $config.GetElementsByTagName('assemblyIdentity', $namespace) |
    Where-Object { $_.GetAttribute('name') -eq 'Microsoft.Identity.Client' } | Select-Object -First 1
if (!$identity) {
    $dependency = $config.CreateElement('dependentAssembly', $namespace)
    $identity = $config.CreateElement('assemblyIdentity', $namespace)
    $identity.SetAttribute('name', 'Microsoft.Identity.Client')
    $identity.SetAttribute('publicKeyToken', '0a613f4dd989e8ae')
    $identity.SetAttribute('culture', 'neutral')
    [void]$dependency.AppendChild($identity)
    [void]$bindings[0].AppendChild($dependency)
}
$redirect = $identity.ParentNode.GetElementsByTagName('bindingRedirect', $namespace) | Select-Object -First 1
if (!$redirect) {
    $redirect = $config.CreateElement('bindingRedirect', $namespace)
    [void]$identity.ParentNode.AppendChild($redirect)
}
$redirect.SetAttribute('oldVersion', "0.0.0.0-$identityVersion")
$redirect.SetAttribute('newVersion', $identityVersion.ToString())

# Keep the runner's installed SDK intact and retain its private assembly probing paths.
[void](New-Item -ItemType Directory -Path $OutputDirectory)
[void](New-Item -ItemType Junction -Path (Join-Path $OutputDirectory 'lib') -Target $lib)
$executable = Join-Path $OutputDirectory 'VsixPublisher.exe'
Copy-Item -LiteralPath $Publisher -Destination $executable
$config.Save("$executable.config")
return $executable
