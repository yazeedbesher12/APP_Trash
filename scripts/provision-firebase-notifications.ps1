[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$expectedProjectRef = 'oleqimlnnkaskphzjyew'
$expectedFirebaseProject = 'wisbin-notifications'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location -LiteralPath $projectRoot

$linkedProjectRef = (Get-Content -LiteralPath 'supabase\.temp\project-ref' -Raw).Trim()
if ($linkedProjectRef -ne $expectedProjectRef) {
  throw "Expected linked project $expectedProjectRef but found $linkedProjectRef."
}

Write-Host 'WISBIN Firebase notification provisioning'
Write-Host "Project root: $projectRoot"
Write-Host "Supabase project: $linkedProjectRef"
Write-Host "Firebase project: $expectedFirebaseProject"
Write-Host 'The private key will not be printed or committed.'

$preflight = npx --yes supabase db query --linked "select 'linked_database_ok' as status;"
if ($LASTEXITCODE -ne 0 -or -not ($preflight -match 'linked_database_ok')) {
  throw 'Linked Supabase database preflight failed.'
}
Write-Host 'Linked database preflight: PASS.'

$serviceAccountPath = (Read-Host 'Paste the full path to the downloaded Firebase service-account JSON file').Trim().Trim('"')
$resolvedServiceAccountPath = (Resolve-Path -LiteralPath $serviceAccountPath).Path
$serviceAccount = Get-Content -LiteralPath $resolvedServiceAccountPath -Raw | ConvertFrom-Json
if ($serviceAccount.type -ne 'service_account' -or
    $serviceAccount.project_id -ne $expectedFirebaseProject -or
    [string]::IsNullOrWhiteSpace($serviceAccount.client_email) -or
    [string]::IsNullOrWhiteSpace($serviceAccount.private_key)) {
  throw 'The selected file is not the expected WISBIN Firebase service account.'
}

$randomBytes = New-Object byte[] 32
$randomGenerator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try {
  $randomGenerator.GetBytes($randomBytes)
} finally {
  $randomGenerator.Dispose()
}
$webhookSecret = -join ($randomBytes | ForEach-Object { $_.ToString('x2') })
$privateKey = ([string]$serviceAccount.private_key).Replace("`r", '').Replace("`n", '\n').Replace('"', '\"')
$temporaryDirectory = Join-Path $projectRoot '.codex-tmp'
New-Item -ItemType Directory -Force -Path $temporaryDirectory | Out-Null
$temporaryEnvironment = Join-Path $temporaryDirectory ("firebase-notifications-{0}.env" -f ([guid]::NewGuid()))
$temporaryVaultSql = Join-Path $temporaryDirectory ("firebase-notifications-{0}.sql" -f ([guid]::NewGuid()))
$resultPath = Join-Path $temporaryDirectory 'firebase-notifications-result.json'
if (Test-Path -LiteralPath $resultPath) {
  Remove-Item -LiteralPath $resultPath -Force
}

try {
  $environmentText = @(
    "FIREBASE_PROJECT_ID=$expectedFirebaseProject"
    "FIREBASE_CLIENT_EMAIL=$($serviceAccount.client_email)"
    "FIREBASE_PRIVATE_KEY=`"$privateKey`""
    "ALERT_WEBHOOK_SECRET=$webhookSecret"
  ) -join [Environment]::NewLine
  [System.IO.File]::WriteAllText($temporaryEnvironment, $environmentText, [System.Text.UTF8Encoding]::new($false))

  npx --yes supabase secrets set --project-ref $expectedProjectRef --env-file $temporaryEnvironment
  if ($LASTEXITCODE -ne 0) { throw 'Supabase Edge Function secret upload failed.' }

  npx --yes supabase functions deploy send-alert-notification --project-ref $expectedProjectRef --use-api
  if ($LASTEXITCODE -ne 0) { throw 'Supabase Edge Function deployment failed.' }

  $webhookUrl = "https://$expectedProjectRef.supabase.co/functions/v1/send-alert-notification"
  $vaultSql = @"
do `$provision`$
declare
  v_secret_id uuid;
begin
  select id into v_secret_id from vault.secrets where name = 'firebase_alert_webhook_secret' limit 1;
  if v_secret_id is null then
    perform vault.create_secret('$webhookSecret', 'firebase_alert_webhook_secret', 'Authenticates WISBIN alert push requests');
  else
    perform vault.update_secret(v_secret_id, '$webhookSecret', 'firebase_alert_webhook_secret', 'Authenticates WISBIN alert push requests');
  end if;

  v_secret_id := null;
  select id into v_secret_id from vault.secrets where name = 'firebase_alert_webhook_url' limit 1;
  if v_secret_id is null then
    perform vault.create_secret('$webhookUrl', 'firebase_alert_webhook_url', 'WISBIN Firebase alert sender endpoint');
  else
    perform vault.update_secret(v_secret_id, '$webhookUrl', 'firebase_alert_webhook_url', 'WISBIN Firebase alert sender endpoint');
  end if;
end
`$provision`$;
"@
  [System.IO.File]::WriteAllText($temporaryVaultSql, $vaultSql, [System.Text.UTF8Encoding]::new($false))
  npx --yes supabase db query --linked --file $temporaryVaultSql
  if ($LASTEXITCODE -ne 0) { throw 'Supabase Vault provisioning failed.' }

  npx --yes supabase db push --dry-run
  if ($LASTEXITCODE -ne 0) { throw 'Supabase migration dry run failed.' }
  npx --yes supabase db push
  if ($LASTEXITCODE -ne 0) { throw 'Supabase migration deployment failed.' }

  @{ success = $true; projectRef = $expectedProjectRef; completedAt = [DateTime]::UtcNow.ToString('o') } |
    ConvertTo-Json | Set-Content -LiteralPath $resultPath -Encoding utf8
  Write-Host 'Notification backend provisioning completed.'
} catch {
  @{ success = $false; projectRef = $expectedProjectRef; error = $_.Exception.Message } |
    ConvertTo-Json | Set-Content -LiteralPath $resultPath -Encoding utf8
  throw
} finally {
  if (Test-Path -LiteralPath $temporaryEnvironment) {
    Remove-Item -LiteralPath $temporaryEnvironment -Force
  }
  if (Test-Path -LiteralPath $temporaryVaultSql) {
    Remove-Item -LiteralPath $temporaryVaultSql -Force
  }
  $serviceAccount = $null
  $privateKey = $null
  $webhookSecret = $null
  [Array]::Clear($randomBytes, 0, $randomBytes.Length)
}
