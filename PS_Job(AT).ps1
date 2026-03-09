function Get-JobFileInfo {
    param([string]$FilePath)

    try {
        $bytes = [System.IO.File]::ReadAllBytes($FilePath)
        
        # Helpers pour lire les données binaires (Source: jobparser.py logic)
        function Read-UInt16($offset) { return [System.BitConverter]::ToUInt16($bytes, $offset) }
        function Read-Int32($offset) { return [System.BitConverter]::ToInt32($bytes, $offset) }

        # Extraction des offsets dynamiques (Source: jobparser.py)
        $AppNameLen = Read-UInt16(70)
        $cursor = 72 + ($AppNameLen * 2)

        # Décodage des chaînes Unicode (Source: jobparser.py)
        $AppName = [System.Text.Encoding]::Unicode.GetString($bytes, 72, ($AppNameLen * 2)).Replace("`0", "")

        $ParamSize = Read-UInt16($cursor)
        $cursor += 2
        $Parameters = ""
        if ($ParamSize -gt 0) {
            $Parameters = [System.Text.Encoding]::Unicode.GetString($bytes, $cursor, ($ParamSize * 2)).Replace("`0", "")
            $cursor += ($ParamSize * 2)
        }

        $WorkDirSize = Read-UInt16($cursor)
        $cursor += 2
        $WorkDir = ""
        if ($WorkDirSize -gt 0) {
            $WorkDir = [System.Text.Encoding]::Unicode.GetString($bytes, $cursor, ($WorkDirSize * 2)).Replace("`0", "")
            $cursor += ($WorkDirSize * 2)
        }

        $UserSize = Read-UInt16($cursor)
        $cursor += 2
        $User = ""
        if ($UserSize -gt 0) {
            $User = [System.Text.Encoding]::Unicode.GetString($bytes, $cursor, ($UserSize * 2)).Replace("`0", "")
        }

        return [PSCustomObject]@{
            Fichier        = Split-Path $FilePath -Leaf
            Application    = $AppName
            Arguments      = $Parameters
            DossierTravail = $WorkDir
            Utilisateur    = $User
            DernierCodeExit = Read-Int32(40) # Offset issu du script original
        }
    } catch {
        return $null
    }
}

# 1. Gestion du répertoire de sortie
$outputDir = Join-Path $PSScriptRoot "out"
if (-not (Test-Path $outputDir)) {
    New-Item -Path $outputDir -ItemType Directory | Out-Null
}

# 2. Collecte des données
$jobPath = "./in"
$allJobs = Get-ChildItem -Path $jobPath -Filter "*.job" | ForEach-Object {
    Get-JobFileInfo -FilePath $_.FullName
} | Where-Object { $_ -ne $null }

# 3. Exportation et Affichage
if ($allJobs) {
    # Génération d'un nom de fichier avec la date
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $csvFile = Join-Path $outputDir "extracted_jobs_$timestamp.csv"
    
    # Sauvegarde en CSV
    $allJobs | Export-Csv -Path $csvFile -NoTypeInformation -Encoding utf8 -Delimiter ";"
    
    Write-Host "Extraction terminée. Fichier sauvegardé dans : $csvFile" -ForegroundColor Green
    
    # Affichage OGV
    $allJobs | Out-GridView -Title "Résultats de l'extraction des fichiers .job"
} else {
    Write-Warning "Aucun fichier .job n'a pu être traité."
}