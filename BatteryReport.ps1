# ============================================================
# Battery Health Checker
# Uses Windows powercfg /batteryreport
# ============================================================

Clear-Host

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "        BATTERY HEALTH CHECK" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

$ComputerName = $env:COMPUTERNAME

# Temporary battery report location
$ReportPath = Join-Path $env:TEMP "BatteryReport.html"

# Remove old report if it exists
if (Test-Path $ReportPath) {
    Remove-Item $ReportPath -Force
}

Write-Host "Generating battery report..." -ForegroundColor Yellow

# Generate Windows battery report
powercfg /batteryreport /output "$ReportPath" | Out-Null

# Check whether report was created
if (-not (Test-Path $ReportPath)) {

    Write-Host ""
    Write-Host "Failed to generate battery report." -ForegroundColor Red
    exit
}

Write-Host "Battery report generated successfully." -ForegroundColor Green
Write-Host ""

# Read HTML report
$HTML = Get-Content $ReportPath -Raw

# ============================================================
# Extract Design Capacity
# ============================================================

$DesignMatch = [regex]::Match(
    $HTML,
    'DESIGN CAPACITY.*?<td[^>]*>(.*?)</td>',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)

# ============================================================
# Extract Full Charge Capacity
# ============================================================

$FullChargeMatch = [regex]::Match(
    $HTML,
    'FULL CHARGE CAPACITY.*?<td[^>]*>(.*?)</td>',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)

# Check whether values were found
if (-not $DesignMatch.Success -or -not $FullChargeMatch.Success) {

    Write-Host "Could not find battery capacity information." -ForegroundColor Red
    Write-Host ""
    Write-Host "The generated report is located at:"
    Write-Host $ReportPath
    exit
}

# Clean extracted values
$DesignCapacityText = $DesignMatch.Groups[1].Value
$FullChargeText = $FullChargeMatch.Groups[1].Value

$DesignCapacityText = $DesignCapacityText -replace '<[^>]+>', ''
$FullChargeText = $FullChargeText -replace '<[^>]+>', ''

$DesignCapacityText = $DesignCapacityText.Trim()
$FullChargeText = $FullChargeText.Trim()

# Remove "mWh" and commas
$DesignCapacity = [double](
    $DesignCapacityText -replace '[^0-9.]', ''
)

$FullChargeCapacity = [double](
    $FullChargeText -replace '[^0-9.]', ''
)

# ============================================================
# Calculate Battery Health
# ============================================================

if ($DesignCapacity -le 0) {

    Write-Host "Invalid design capacity." -ForegroundColor Red
    exit
}

$BatteryHealth = [math]::Round(
    ($FullChargeCapacity / $DesignCapacity) * 100,
    2
)

# ============================================================
# Get Current Battery Charge
# ============================================================

$Battery = Get-CimInstance Win32_Battery `
    -ErrorAction SilentlyContinue

if ($Battery) {
    $CurrentCharge = $Battery.EstimatedChargeRemaining
}
else {
    $CurrentCharge = "N/A"
}

# ============================================================
# Determine Battery Status
# ============================================================

if ($BatteryHealth -ge 80) {

    $Status = "GOOD"
    $StatusColor = "Green"

}
elseif ($BatteryHealth -ge 60) {

    $Status = "WARNING"
    $StatusColor = "Yellow"

}
else {

    $Status = "CRITICAL"
    $StatusColor = "Red"
}

# ============================================================
# Display Result
# ============================================================

Write-Host "Computer Name : " -NoNewline
Write-Host $ComputerName -ForegroundColor White

Write-Host ""
Write-Host "Design Capacity      : $DesignCapacity mWh"
Write-Host "Full Charge Capacity : $FullChargeCapacity mWh"

Write-Host "Battery Health       : " -NoNewline
Write-Host "$BatteryHealth%" -ForegroundColor $StatusColor

Write-Host "Current Charge       : $CurrentCharge%"

Write-Host ""
Write-Host "Status               : " -NoNewline
Write-Host $Status -ForegroundColor $StatusColor

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan

# ============================================================
# Remove Temporary Report
# ============================================================

Remove-Item $ReportPath -Force -ErrorAction SilentlyContinue