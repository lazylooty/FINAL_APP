# Автоматический перезапуск бесплатного туннеля Tunnelmole к приложению на порту 8000.
# Бесплатный туннель Tunnelmole закрывается примерно через 60 минут, а также может
# переставать отвечать при смене VPN-адреса. Скрипт следит за доступностью ссылки:
# - при закрытии процесса или если ссылка перестала отвечать — перезапускает туннель;
# - показывает новую публичную ссылку;
# - обновляет файл CURRENT_URL.md и пушит его в GitHub.
#
# Запуск: двойной клик по start-tunnel.bat (или):
#   powershell -ExecutionPolicy Bypass -File .\start-tunnel.ps1
#
# Окно PowerShell должно оставаться открытым, пока нужна публичная ссылка.

$ErrorActionPreference = "SilentlyContinue"
$port = 8000
$root = $PSScriptRoot
$urlFile = Join-Path $root "tunnel-url.txt"

function Test-App {
    try {
        $r = Invoke-WebRequest -Uri "http://127.0.0.1:$port/health" -UseBasicParsing -TimeoutSec 5
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Test-PublicLink {
    param([string]$link)
    try {
        $r = Invoke-WebRequest -Uri "$link/health" -UseBasicParsing -TimeoutSec 10
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Stop-Tunnel {
    param($proc)
    if ($proc -and -not $proc.HasExited) {
        & taskkill /F /T /PID $proc.Id 2>$null | Out-Null
    }
}

function Publish-Link {
    param([string]$link)
    $stamp = Get-Date -Format "dd.MM.yyyy HH:mm"
    $md = "# Актуальная ссылка на приложение`n`n" +
          "**Открыть:** [$link]($link)`n`n" +
          "Обновлено: $stamp`n`n" +
          "> Файл обновляется автоматически скриптом ``start-tunnel.ps1`` при каждом перезапуске туннеля.`n" +
          "> Если ссылка не открывается — подождите минуту, идёт перезапуск туннеля.`n"

    $repoFile = Join-Path $root "CURRENT_URL.md"
    $old = ""
    if (Test-Path $repoFile) {
        $old = [System.IO.File]::ReadAllText($repoFile, [System.Text.Encoding]::UTF8)
    }
    if ($old.Trim() -eq $md.Trim()) { return }

    [System.IO.File]::WriteAllText($repoFile, $md, (New-Object System.Text.UTF8Encoding($false)))
    Push-Location $root
    git add CURRENT_URL.md 2>$null | Out-Null
    git commit -m "Обновление ссылки туннеля" --quiet 2>$null | Out-Null
    git push origin HEAD --quiet 2>$null | Out-Null
    $pushOk = ($LASTEXITCODE -eq 0)
    Pop-Location
    if ($pushOk) {
        Write-Host "Ссылка опубликована на GitHub в файле CURRENT_URL.md." -ForegroundColor Green
    } else {
        Write-Host "Не удалось обновить CURRENT_URL.md на GitHub — проверьте git push вручную." -ForegroundColor Yellow
    }
}

Write-Host "Проверяю приложение на http://127.0.0.1:$port ..."
if (-not (Test-App)) {
    Write-Host "Приложение не отвечает — запускаю контейнеры Docker..." -ForegroundColor Yellow
    docker compose -f (Join-Path $root "docker-compose.yml") up -d
    Start-Sleep -Seconds 6
}
if (Test-App) {
    Write-Host "Приложение работает." -ForegroundColor Green
} else {
    Write-Host "Приложение пока не отвечает, туннель всё равно попробую запустить..." -ForegroundColor Yellow
}

while ($true) {
    $out = Join-Path $env:TEMP "tunnelmole-myais.out.log"
    $err = Join-Path $env:TEMP "tunnelmole-myais.err.log"
    Remove-Item $out, $err -ErrorAction SilentlyContinue

    $proc = Start-Process -FilePath "cmd.exe" `
        -ArgumentList "/c", "npx -y tunnelmole $port" `
        -RedirectStandardOutput $out -RedirectStandardError $err `
        -WindowStyle Hidden -PassThru

    $url = $null
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 750
        $txt = Get-Content $out -Raw -ErrorAction SilentlyContinue
        if ($txt -match 'https://[a-z0-9-]+\.tunnelmole\.net') {
            $url = $Matches[0]
            break
        }
        if ($proc.HasExited) { break }
    }

    if (-not $url) {
        Write-Host "Не удалось получить ссылку, перезапуск через 5 секунд..." -ForegroundColor Yellow
        Stop-Tunnel $proc
        Start-Sleep -Seconds 5
        continue
    }

    $url | Set-Content -Path $urlFile -Encoding UTF8
    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Green
    Write-Host " Публичная ссылка: $url" -ForegroundColor Green
    Write-Host "==================================================" -ForegroundColor Green
    Write-Host "Ссылка также сохранена в файле tunnel-url.txt"

    # Ждём, пока туннель реально начнёт отвечать
    $ok = $false
    for ($j = 0; $j -lt 15; $j++) {
        Start-Sleep -Seconds 2
        if (Test-PublicLink $url) { $ok = $true; break }
        if ($proc.HasExited) { break }
    }

    if (-not $ok) {
        Write-Host "Туннель не отвечает (проверь VPN/интернет). Перезапускаю..." -ForegroundColor Yellow
        Stop-Tunnel $proc
        Start-Sleep -Seconds 4
        continue
    }

    Write-Host "Туннель работает. Слежу за доступностью..." -ForegroundColor Green
    Publish-Link $url

    # Следим: процесс жив и ссылка отвечает. При сбое — перезапуск.
    $fails = 0
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 20
        if ($proc.HasExited) { break }
        if (Test-PublicLink $url) {
            $fails = 0
        } else {
            $fails++
            Write-Host "($(Get-Date -Format 'HH:mm:ss')) Ссылка не отвечает ($fails/2)..." -ForegroundColor Yellow
            if ($fails -ge 2) { break }
        }
    }

    Stop-Tunnel $proc
    Write-Host ""
    Write-Host "$(Get-Date -Format 'HH:mm:ss') Туннель остановился. Перезапускаю..." -ForegroundColor Yellow
    Start-Sleep -Seconds 4
}
