[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$ResultPath
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$linkedRefPath = Join-Path $projectRoot 'supabase\.temp\project-ref'
$projectRef = 'oleqimlnnkaskphzjyew'
$deviceCode = 'WISBIN_DEV_001'
$functionBaseUrl = "https://$projectRef.supabase.co/functions/v1"
$functionNames = @(
  'device-heartbeat',
  'ingest-waste-event',
  'update-bin-level',
  'ingest-alert',
  'poll-device-commands',
  'report-command-result'
)
$result = [ordered]@{
  completed = $false
  project_ref = $projectRef
  device_code = $deviceCode
}

function Invoke-LinkedQuery {
  param([Parameter(Mandatory = $true)][string]$Sql)

  Push-Location -LiteralPath $projectRoot
  try {
    $output = $Sql | npx supabase db query --linked --output json
    if ($LASTEXITCODE -ne 0) {
      throw 'The linked Supabase database query failed.'
    }
    $parsed = ($output -join "`n") | ConvertFrom-Json
    return $parsed.rows
  }
  finally {
    Pop-Location
  }
}

function Get-PlainText {
  param([Parameter(Mandatory = $true)][Security.SecureString]$SecureValue)

  $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureValue)
  try {
    return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
  }
  finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
  }
}

function Get-Sha256Hex {
  param([Parameter(Mandatory = $true)][string]$Value)

  $sha256 = [Security.Cryptography.SHA256]::Create()
  try {
    $bytes = [Text.Encoding]::UTF8.GetBytes($Value)
    try {
      $digest = $sha256.ComputeHash($bytes)
      try {
        return ([BitConverter]::ToString($digest)).Replace('-', '').ToLowerInvariant()
      }
      finally {
        [Array]::Clear($digest, 0, $digest.Length)
      }
    }
    finally {
      [Array]::Clear($bytes, 0, $bytes.Length)
    }
  }
  finally {
    $sha256.Dispose()
  }
}

function Invoke-DeviceRequest {
  param(
    [Parameter(Mandatory = $true)][string]$FunctionName,
    [Parameter(Mandatory = $true)][hashtable]$Headers,
    [Parameter(Mandatory = $true)][string]$Body
  )

  try {
    $response = Invoke-WebRequest -UseBasicParsing `
      -Uri "$functionBaseUrl/$FunctionName" -Method Post `
      -ContentType 'application/json' -Headers $Headers -Body $Body
    return [pscustomobject]@{
      StatusCode = [int]$response.StatusCode
      Content = $response.Content
    }
  }
  catch {
    $response = $_.Exception.Response
    if ($null -eq $response) {
      throw 'The Edge Function request failed without an HTTP response.'
    }
    $statusCode = [int]$response.StatusCode
    if ($response -is [Net.HttpWebResponse]) {
      $reader = [IO.StreamReader]::new($response.GetResponseStream())
      try {
        $content = $reader.ReadToEnd()
      }
      finally {
        $reader.Dispose()
      }
    }
    elseif ($null -ne $response.Content) {
      $content = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    }
    else {
      $content = ''
    }
    return [pscustomobject]@{
      StatusCode = $statusCode
      Content = $content
    }
  }
}

try {
  Write-Host 'WISBIN secure Edge secret rotation and smoke test'
  if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'pubspec.yaml'))) {
    throw "Flutter project root not found at $projectRoot."
  }
  if (-not (Test-Path -LiteralPath $linkedRefPath)) {
    throw 'The existing local Supabase linked-project state was not found.'
  }
  $linkedRef = (Get-Content -Raw -LiteralPath $linkedRefPath).Trim()
  if ($linkedRef -ne $projectRef) {
    throw "Refusing to continue: expected linked project $projectRef."
  }
  Write-Host "Project root: $projectRoot"
  Write-Host "Linked project: $linkedRef"

  $preflightSql = @"
select
  count(*)::int as dev_device_count,
  bool_and(is_active) as device_active,
  max(state) as device_state,
  (select count(*)::int
   from public.device_credentials dc
   join public.devices d2 on d2.id = dc.device_id
   where d2.device_code = '$deviceCode'
     and dc.is_active and dc.revoked_at is null) as credential_count,
  (select max(token_sha256)
   from public.device_credentials dc
   join public.devices d3 on d3.id = dc.device_id
   where d3.device_code = '$deviceCode'
     and dc.is_active and dc.revoked_at is null) as previous_hash
from public.devices
where device_code = '$deviceCode';
"@
  $preflightRows = @(Invoke-LinkedQuery -Sql $preflightSql)
  $preflight = $preflightRows[0]
  if (
    $null -eq $preflight -or
    $preflight.dev_device_count -ne 1 -or
    $preflight.device_active -ne $true
  ) {
    throw 'The active development device preflight failed.'
  }
  $result.credential_count_before = [int]$preflight.credential_count
  Write-Host 'Linked database preflight: PASS.'
  Write-Host 'The token remains hidden and is never written to disk or command output.'
  Write-Host 'Generate a new token and store it securely on the Raspberry Pi.'
  $secureToken = Read-Host 'Enter the NEW token for WISBIN_DEV_001' -AsSecureString
  if ($secureToken.Length -lt 32 -or $secureToken.Length -gt 512) {
    throw 'The device token must contain between 32 and 512 characters.'
  }

  $plainToken = Get-PlainText -SecureValue $secureToken
  try {
    $tokenHash = Get-Sha256Hex -Value $plainToken
    if ($preflight.previous_hash -and $tokenHash -eq $preflight.previous_hash) {
      throw 'The new token must not reuse the previous device credential.'
    }

    $temporaryDirectory = Join-Path ([IO.Path]::GetTempPath()) `
      ('wisbin-secret-' + [Guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $temporaryDirectory)
    $secretFile = Join-Path $temporaryDirectory 'edge-secrets.env'
    try {
      [IO.File]::WriteAllLines($secretFile, @(
        "WISBIN_DEVICE_CODE=$deviceCode",
        "WISBIN_DEVICE_TOKEN_HASH=$tokenHash"
      ))
      Push-Location -LiteralPath $projectRoot
      try {
        $secretOutput = & npx supabase secrets set --env-file $secretFile `
          --project-ref $projectRef --output json
        if ($LASTEXITCODE -ne 0) {
          throw 'Setting the Edge Function secrets failed.'
        }
      }
      finally {
        Pop-Location
      }
    }
    finally {
      if (Test-Path -LiteralPath $secretFile) {
        Remove-Item -LiteralPath $secretFile -Force
      }
      if (Test-Path -LiteralPath $temporaryDirectory) {
        Remove-Item -LiteralPath $temporaryDirectory -Force
      }
    }
    $tokenHash = $null
    $secretOutput = $null

    Push-Location -LiteralPath $projectRoot
    try {
      $listedSecrets = & npx supabase secrets list `
        --project-ref $projectRef --output json
      if ($LASTEXITCODE -ne 0) {
        throw 'Verifying the Edge Function secrets failed.'
      }
      $secretNames = @(($listedSecrets -join "`n") | ConvertFrom-Json | ForEach-Object { $_.name })
      if (
        'WISBIN_DEVICE_CODE' -notin $secretNames -or
        'WISBIN_DEVICE_TOKEN_HASH' -notin $secretNames
      ) {
        throw 'The required Edge Function secrets were not found after rotation.'
      }
      $listedSecrets = $null
      $secretNames = $null

      foreach ($functionName in $functionNames) {
        & npx supabase functions deploy $functionName `
          --project-ref $projectRef --use-api
        if ($LASTEXITCODE -ne 0) {
          throw "Deploying $functionName failed."
        }
      }
    }
    finally {
      Pop-Location
    }
    $result.secrets_configured = $true
    $result.functions_deployed = $functionNames.Count

    $headers = @{
      'x-device-code' = $deviceCode
      'x-device-token' = $plainToken
    }
    $heartbeatBody = @{
      state = [string]$preflight.device_state
    } | ConvertTo-Json -Compress
    $heartbeat = Invoke-DeviceRequest -FunctionName 'device-heartbeat' `
      -Headers $headers -Body $heartbeatBody
    if ($heartbeat.StatusCode -ne 200 -or -not ($heartbeat.Content | ConvertFrom-Json).ok) {
      throw 'The new Edge secret did not authenticate the development device.'
    }
    $result.valid_token_heartbeat_status = $heartbeat.StatusCode

    $invalidHeaders = @{
      'x-device-code' = $deviceCode
      'x-device-token' = 'invalid-' + [Guid]::NewGuid().ToString('N')
    }
    $invalidResponse = Invoke-DeviceRequest -FunctionName 'device-heartbeat' `
      -Headers $invalidHeaders -Body $heartbeatBody
    $invalidBody = $invalidResponse.Content | ConvertFrom-Json
    if (
      $invalidResponse.StatusCode -ne 401 -or
      $invalidBody.error -ne 'invalid_device_credentials'
    ) {
      throw 'An invalid device token was not rejected as expected.'
    }
    $result.invalid_token_status = $invalidResponse.StatusCode

    $serverStateSql = @"
select
  to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') as server_now,
  b.current_fill_percent
from public.devices d
join public.bins b on b.device_id = d.id and b.bin_number = 1
where d.device_code = '$deviceCode';
"@
    $serverStateRows = @(Invoke-LinkedQuery -Sql $serverStateSql)
    $serverState = $serverStateRows[0]
    $currentFill = [decimal]$serverState.current_fill_percent
    $newFill = if ($currentFill -le 99.25) {
      $currentFill + [decimal]0.50
    } else {
      $currentFill - [decimal]0.50
    }
    $idempotencyKey = 'secret-smoke-' + [Guid]::NewGuid().ToString('N')
    $payload = @{
      bin_number = 1
      fill_percent = $newFill
      sensor_status = 'ok'
      reading_at = [string]$serverState.server_now
      idempotency_key = $idempotencyKey
    } | ConvertTo-Json -Compress

    $first = Invoke-DeviceRequest -FunctionName 'update-bin-level' `
      -Headers $headers -Body $payload
    $firstBody = $first.Content | ConvertFrom-Json
    if ($first.StatusCode -ne 201 -or -not $firstBody.ok -or $firstBody.duplicate) {
      throw 'The first bin-level smoke request did not create a reading.'
    }
    $second = Invoke-DeviceRequest -FunctionName 'update-bin-level' `
      -Headers $headers -Body $payload
    $secondBody = $second.Content | ConvertFrom-Json
    if ($second.StatusCode -ne 200 -or -not $secondBody.ok -or -not $secondBody.duplicate) {
      throw 'The repeated bin-level request was not reported as a duplicate.'
    }

    $verificationSql = @"
select
  count(br.id)::int as matching_reading_count,
  max(br.fill_percent) as reading_fill_percent,
  max(b.current_fill_percent) as current_fill_percent
from public.devices d
join public.bins b on b.device_id = d.id and b.bin_number = 1
left join public.bin_readings br
  on br.bin_id = b.id and br.idempotency_key = '$idempotencyKey'
where d.device_code = '$deviceCode';
"@
    $verificationRows = @(Invoke-LinkedQuery -Sql $verificationSql)
    $verified = $verificationRows[0]
    if (
      $verified.matching_reading_count -ne 1 -or
      [decimal]$verified.reading_fill_percent -ne $newFill -or
      [decimal]$verified.current_fill_percent -ne $newFill
    ) {
      throw 'The bin-level database verification failed.'
    }

    $result.first_http_status = $first.StatusCode
    $result.second_http_status = $second.StatusCode
    $result.second_duplicate = [bool]$secondBody.duplicate
    $result.matching_reading_count = [int]$verified.matching_reading_count
    $result.bin_1_fill_percent = $newFill
    $result.idempotency_key = $idempotencyKey
    $result.completed = $true
    Write-Host 'Secret authentication and smoke tests: PASS.'
  }
  finally {
    $headers = $null
    $invalidHeaders = $null
    $payload = $null
    $heartbeatBody = $null
    $plainToken = $null
    $secureToken.Dispose()
  }
}
catch {
  $result.error = $_.Exception.Message
  Write-Host ('Workflow failed: ' + $_.Exception.Message) -ForegroundColor Red
}
finally {
  $result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $ResultPath -Encoding UTF8
  Write-Host 'Safe result written. No plaintext token or token hash was stored in the result.'
  Read-Host 'Press Enter to close this window'
}
