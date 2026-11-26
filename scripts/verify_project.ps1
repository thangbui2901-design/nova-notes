$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    $swiftFiles = Get-ChildItem -Recurse -Filter *.swift
    Write-Output "Swift files found: $($swiftFiles.Count)"
    $errors = @()

    foreach ($f in $swiftFiles) {
        $raw = Get-Content -Raw -Encoding UTF8 $f.FullName
        if ($raw -match '(sk-[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{35}|ghp_[A-Za-z0-9]{36})') {
            $errors += "Potential secret in $($f.FullName)"
        }
        $clean = [regex]::Replace($raw, '/\*[\s\S]*?\*/', '')
        $clean = [regex]::Replace($clean, '//.*', '')
        $clean = [regex]::Replace($clean, '"(?:\\.|[^"\\])*"', '""')
        $openCurly = ($clean.ToCharArray() | Where-Object { $_ -eq '{' }).Count
        $closeCurly = ($clean.ToCharArray() | Where-Object { $_ -eq '}' }).Count
        $openParen = ($clean.ToCharArray() | Where-Object { $_ -eq '(' }).Count
        $closeParen = ($clean.ToCharArray() | Where-Object { $_ -eq ')' }).Count
        if ($openCurly -ne $closeCurly) { $errors += "Unbalanced braces in $($f.Name): $openCurly vs $closeCurly" }
        if ($openParen -ne $closeParen) { $errors += "Unbalanced parens in $($f.Name): $openParen vs $closeParen" }

        # Learned Swift 6 / SwiftData guardrails:
        if ($raw -match 'SortDescriptor\(\\\w+\.isPinned') {
            $errors += "Invalid Bool SortDescriptor on isPinned in $($f.Name)"
        }
        if ($raw -match '\?\?\s*\(\s*try\b') {
            $errors += "Throwing operator ?? (try ...) without outer try in $($f.Name)"
        }
        if ($raw -match '(\&\&|\|\||\?\?)\s*\(?\s*(try\s+)?await\b') {
            $errors += "Async call inside autoclosure operator (&& / || / ??) in $($f.Name)"
        }
        if ($f.FullName -like "*\Packages\NOVAModules\Sources\*") {
            if ($raw -match '\.topBarTrailing|\.topBarLeading|\.navigationBarTrailing|\.navigationBarLeading') {
                $errors += "Cross-platform SPM violation (iOS-only toolbar placement) in $($f.Name)"
            }
            if ($raw -match 'import SwiftUI' -and $raw -match 'import DataLayer') {
                foreach ($line in ($raw -split "`n")) {
                    if ($line -match '(?<!SwiftUI\.)(?<!DataLayer\.)\bSection\s*\(') {
                        $errors += "Ambiguous Section(...) call (use SwiftUI.Section) in $($f.Name): $($line.Trim())"
                    }
                }
            }
        }
        if ($f.FullName -like "*\Packages\NOVAModules\Tests\*") {
            if ($raw -match 'return\s+\w+\.container\.mainContext') {
                $errors += "SwiftData ARC trap: returning container.mainContext without retaining controller in $($f.Name)"
            }
        }
    }

    # Verify AppIcon and NOVALogo exist
    foreach ($asset in @("App\Assets.xcassets\AppIcon.appiconset\AppIcon.png", "App\Assets.xcassets\NOVALogo.imageset\NOVALogo.png")) {
        if (-not (Test-Path $asset)) {
            $errors += "Missing required image asset: $asset"
        }
    }

    # Verify all 32 CloudKit-compatible SwiftData models
    $modelFiles = Get-ChildItem "Packages/NOVAModules/Sources/DataLayer/Models" -Filter *.swift
    $foundModels = @{}
    $inverses = @()
    foreach ($mf in $modelFiles) {
        $text = Get-Content -Raw -Encoding UTF8 $mf.FullName
        if ($text -match '@Attribute\(\.unique\)' -or $text -match '\.unique\b') { $errors += "CloudKit violation: .unique in $($mf.Name)" }
        if ($text -match 'deleteRule:\s*\.deny') { $errors += "CloudKit violation: .deny in $($mf.Name)" }
        $blocks = $text -split '(?=@Model\b)'
        foreach ($b in $blocks) {
            if (-not $b.StartsWith('@Model')) { continue }
            if ($b -match 'public\s+final\s+class\s+(\w+)\s*:\s*NOVAModelMetadata') {
                $mName = $Matches[1]
                $foundModels[$mName] = $b
                foreach ($req in @('public var id: UUID = UUID()','public var createdAt: Date = Date()','public var updatedAt: Date = Date()','public var isSoftDeleted: Bool = false','public var deletedAt: Date? = nil','public var syncVersion: Int = 1','public var lastModifiedDeviceID: String = ""')) {
                    if (-not $b.Contains($req)) { $errors += "Model $mName missing $req" }
                }
                foreach ($line in ($b -split "`n")) {
                    $t = $line.Trim()
                    if ($t.StartsWith('public var ') -and -not $t.Contains('{') -and -not $t.Contains('=')) {
                        $errors += "Model $mName stored var without default: $t"
                    }
                }
                foreach ($m in [regex]::Matches($b, 'inverse:\s*\\(\w+)\.(\w+)')) {
                    $inverses += [pscustomobject]@{ Src = $mName; Target = $m.Groups[1].Value; Prop = $m.Groups[2].Value }
                }
            } else {
                $errors += "@Model block missing NOVAModelMetadata in $($mf.Name)"
            }
        }
    }

    $schemaText = Get-Content -Raw -Encoding UTF8 "Packages/NOVAModules/Sources/DataLayer/Schema/NOVASchemaV1.swift"
    $required = @('Subject','Notebook','Section','NotePage','Tag','NoteTag','DrawingDocument','PDFDocument','PDFAnnotation','MediaAsset','PaperTemplate','FlashcardDeck','Flashcard','ReviewProgress','Quiz','QuizQuestion','QuizAttempt','StudySession','StudyTask','StudyGoal','StudySchedule','StudyStatistics','AIConversation','AIMessage','AISummary','AIStudyMaterial','AIJob','AISourceReference','SyncMetadata','BackupRecord','AppSettings','UserPreference')
    foreach ($r in $required) {
        if (-not $foundModels.ContainsKey($r)) { $errors += "Missing model: $r" }
        if (-not $schemaText.Contains("$r.self")) { $errors += "Missing from NOVASchemaV1: $r.self" }
    }
    foreach ($inv in $inverses) {
        if (-not $foundModels.ContainsKey($inv.Target)) {
            $errors += "Inverse target model $($inv.Target) missing (from $($inv.Src))"
        } elseif ($foundModels[$inv.Target] -notmatch "public\s+var\s+$($inv.Prop)\s*:[^\r\n=]*\?\s*=\s*nil") {
            $errors += "Inverse target prop $($inv.Target).$($inv.Prop) missing or non-optional (from $($inv.Src))"
        }
    }

    Write-Output "Models verified: $($foundModels.Count) / $($required.Count)"
    Write-Output "Inverses verified: $($inverses.Count)"
    if ($errors.Count -gt 0) {
        Write-Output "ERRORS:"
        $errors | ForEach-Object { Write-Output "  - $_" }
        exit 1
    } else {
        Write-Output "ALL PHASES 1-8 STATIC & GUARDRAIL CHECKS PASSED"
    }
} finally {
    Pop-Location
}
