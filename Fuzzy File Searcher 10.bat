@echo off
setlocal enabledelayedexpansion

echo.
echo ====================================
echo       Fuzzy File/Directory Search
echo ====================================
echo.
set /p "searchTerm=Enter search term: "

if "%searchTerm%"=="" (
    echo Error: Search term cannot be empty
    pause
    exit /b 1
)

echo.

REM Create temporary PowerShell script
set "tempScript=%TEMP%\fuzzy-search-%RANDOM%.ps1"

(
echo param^(
echo     [Parameter^(Mandatory=$true^)]
echo     [string]$SearchTerm
echo ^)
echo.
echo function Get-LevenshteinDistance {
echo     param^(
echo         [string]$String1,
echo         [string]$String2
echo     ^)
echo.    
echo     $len1 = $String1.Length
echo     $len2 = $String2.Length
echo.    
echo     $distance = New-Object 'object[,]' ^($len1 + 1^), ^($len2 + 1^)
echo.    
echo     for ^($i = 0; $i -le $len1; $i++^) {
echo         $distance[$i, 0] = $i
echo     }
echo     for ^($j = 0; $j -le $len2; $j++^) {
echo         $distance[0, $j] = $j
echo     }
echo.    
echo     for ^($i = 1; $i -le $len1; $i++^) {
echo         for ^($j = 1; $j -le $len2; $j++^) {
echo             $cost = if ^($String1[$i-1] -eq $String2[$j-1]^) { 0 } else { 1 }
echo.            
echo             $deletion = [int]$distance[^($i-1^), $j] + 1
echo             $insertion = [int]$distance[$i, ^($j-1^)] + 1
echo             $substitution = [int]$distance[^($i-1^), ^($j-1^)] + $cost
echo.            
echo             $distance[$i, $j] = [Math]::Min^([Math]::Min^($deletion, $insertion^), $substitution^)
echo         }
echo     }
echo.    
echo     return [int]$distance[$len1, $len2]
echo }
echo.
echo function Get-FuzzyScore {
echo     param^(
echo         [string]$Target,
echo         [string]$Query
echo     ^)
echo.    
echo     $target = $Target.ToLower^(^)
echo     $query = $Query.ToLower^(^)
echo.    
echo     if ^($target -eq $query^) {
echo         return 1000
echo     }
echo.    
echo     if ^($target.StartsWith^($query^)^) {
echo         return 800
echo     }
echo.    
echo     if ^($target.Contains^($query^)^) {
echo         return 600
echo     }
echo.    
echo     $distance = Get-LevenshteinDistance -String1 $target -String2 $query
echo.    
echo     $maxLen = [Math]::Max^($target.Length, $query.Length^)
echo     if ^($maxLen -eq 0^) { return 0 }
echo.    
echo     $similarity = 1 - ^($distance / $maxLen^)
echo     $score = [Math]::Floor^($similarity * 500^)
echo.    
echo     if ^($target[0] -eq $query[0]^) {
echo         $score += 50
echo     }
echo.    
echo     $lengthDiff = [Math]::Abs^($target.Length - $query.Length^)
echo     $score -= $lengthDiff * 2
echo.    
echo     return [Math]::Max^($score, 0^)
echo }
echo.
echo Write-Host "Searching for: $SearchTerm" -ForegroundColor Cyan
echo Write-Host "Scanning current directory and subdirectories..." -ForegroundColor Gray
echo Write-Host ""
echo.
echo $results = @^(^)
echo $dirCount = 0
echo $fileCount = 0
echo $matchCount = 0
echo.
echo Write-Host "Scanning directories..." -NoNewline -ForegroundColor Gray
echo Get-ChildItem -Path . -Directory -Recurse -ErrorAction SilentlyContinue ^| ForEach-Object {
echo     $dirCount++
echo     if ^($dirCount %% 10 -eq 0^) {
echo         Write-Host "." -NoNewline -ForegroundColor Gray
echo     }
echo     $score = Get-FuzzyScore -Target $_.Name -Query $SearchTerm
echo     if ^($score -gt 0^) {
echo         $matchCount++
echo         $results += [PSCustomObject]@{
echo             Type = "DIR "
echo             Name = $_.Name
echo             Path = $_.FullName
echo             Score = $score
echo         }
echo     }
echo }
echo Write-Host " Done! ^($dirCount directories scanned^)" -ForegroundColor Green
echo.
echo Write-Host "Scanning files..." -NoNewline -ForegroundColor Gray
echo Get-ChildItem -Path . -File -Recurse -ErrorAction SilentlyContinue ^| ForEach-Object {
echo     $fileCount++
echo     if ^($fileCount %% 50 -eq 0^) {
echo         Write-Host "." -NoNewline -ForegroundColor Gray
echo     }
echo     $score = Get-FuzzyScore -Target $_.Name -Query $SearchTerm
echo     if ^($score -gt 0^) {
echo         $matchCount++
echo         $results += [PSCustomObject]@{
echo             Type = "FILE"
echo             Name = $_.Name
echo             Path = $_.FullName
echo             Score = $score
echo         }
echo     }
echo }
echo Write-Host " Done! ^($fileCount files scanned^)" -ForegroundColor Green
echo Write-Host ""
echo Write-Host "Found $matchCount total matches" -ForegroundColor Cyan
echo Write-Host ""
echo.
echo $topResults = $results ^| Sort-Object -Property Score -Descending ^| Select-Object -First 10
echo.
echo if ^($topResults.Count -eq 0^) {
echo     Write-Host "No matches found." -ForegroundColor Yellow
echo } else {
echo     Write-Host "Top $^($topResults.Count^) matches:" -ForegroundColor Green
echo     Write-Host ^("=" * 80^) -ForegroundColor Gray
echo.    
echo     $rank = 1
echo     foreach ^($result in $topResults^) {
echo         Write-Host ^("[{0}] " -f $rank^) -NoNewline -ForegroundColor Cyan
echo         Write-Host ^("{0} " -f $result.Type^) -NoNewline -ForegroundColor $^(if ^($result.Type -eq "DIR "^) { "Blue" } else { "White" }^)
echo         Write-Host $result.Name -ForegroundColor Yellow
echo         Write-Host ^("     Score: {0}" -f $result.Score^) -ForegroundColor Gray
echo         Write-Host ^("     Path:  {0}" -f $result.Path^) -ForegroundColor Gray
echo         Write-Host ""
echo         $rank++
echo     }
echo }
) > "%tempScript%"

REM Run the PowerShell script
powershell.exe -ExecutionPolicy Bypass -NoProfile -File "%tempScript%" "%searchTerm%"

REM Clean up
del "%tempScript%" 2>nul

pause
