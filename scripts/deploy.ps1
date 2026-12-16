[CmdletBinding()]
param(
  [string]$Message = 'Deploy portfolio',
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$sourceRepository = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$pagesRepository = 'C:\Projects\GitHub\martinwltzko.github.io'
$sourceGitDirectory = Join-Path $sourceRepository '.git'
$pagesGitDirectory = Join-Path $pagesRepository '.git'

if (-not (Test-Path -LiteralPath $sourceGitDirectory -PathType Container)) {
  throw "Portfolio repository not found at: $sourceRepository"
}

if (-not (Test-Path -LiteralPath $pagesGitDirectory -PathType Container)) {
  throw "GitHub Pages repository not found at: $pagesRepository"
}

$sourceGit = @('-c', "safe.directory=$($sourceRepository.Replace('\', '/'))", '-C', $sourceRepository)
$safeGit = @('-c', "safe.directory=$($pagesRepository.Replace('\', '/'))", '-C', $pagesRepository)
$sourceChanges = & git @sourceGit status --porcelain

if ($LASTEXITCODE -ne 0) {
  throw 'Could not inspect the portfolio source repository.'
}

$existingChanges = & git @safeGit status --porcelain

if ($LASTEXITCODE -ne 0) {
  throw 'Could not inspect the GitHub Pages repository.'
}

if ($existingChanges) {
  throw "The GitHub Pages repository has uncommitted changes. Review or commit them before deploying."
}

if ($DryRun) {
  if ($sourceChanges) {
    Write-Host 'The portfolio source has changes that would be committed and pushed.'
  } else {
    Write-Host 'The portfolio source is already committed.'
  }
} elseif ($sourceChanges) {
  Write-Host 'Committing portfolio source...'
  & git @sourceGit add --all

  if ($LASTEXITCODE -ne 0) {
    throw 'Could not stage the portfolio source changes.'
  }

  & git @sourceGit commit -m $Message

  if ($LASTEXITCODE -ne 0) {
    throw 'Could not create the portfolio source commit.'
  }

  $sourceBranch = & git @sourceGit branch --show-current

  if ($LASTEXITCODE -ne 0 -or -not $sourceBranch) {
    throw 'Could not determine the portfolio source branch.'
  }

  & git @sourceGit push origin $sourceBranch

  if ($LASTEXITCODE -ne 0) {
    throw 'The portfolio source commit was created locally, but could not be pushed to GitHub.'
  }
}

Write-Host 'Building portfolio...'
& npm --prefix $sourceRepository run build

if ($LASTEXITCODE -ne 0) {
  throw 'Portfolio build failed. Nothing was deployed.'
}

Write-Host 'Synchronizing GitHub Pages source...'
if ($DryRun) {
  & robocopy $sourceRepository $pagesRepository /MIR /L /XD '.git' 'node_modules' 'dist' '.astro' '.agents' '.claude' 'docs'
} else {
  & robocopy $sourceRepository $pagesRepository /MIR /XD '.git' 'node_modules' 'dist' '.astro' '.agents' '.claude' 'docs'
}
$robocopyExitCode = $LASTEXITCODE

if ($robocopyExitCode -gt 7) {
  throw "File synchronization failed with Robocopy exit code $robocopyExitCode."
}

if ($DryRun) {
  Write-Host 'Dry run completed. No GitHub Pages files were changed.'
  exit 0
}

& git @safeGit add --all

if ($LASTEXITCODE -ne 0) {
  throw 'Could not stage the GitHub Pages changes.'
}

& git @safeGit diff --cached --quiet
$hasChanges = $LASTEXITCODE -eq 1

if ($LASTEXITCODE -gt 1) {
  throw 'Could not inspect the staged GitHub Pages changes.'
}

if (-not $hasChanges) {
  Write-Host 'No deployment changes detected.'
  exit 0
}

& git @safeGit commit -m $Message

if ($LASTEXITCODE -ne 0) {
  throw 'Could not create the deployment commit.'
}

& git @safeGit push origin main

if ($LASTEXITCODE -ne 0) {
  throw 'The deployment commit was created locally, but could not be pushed to GitHub.'
}

Write-Host 'Deployment pushed. GitHub Actions will now build and publish the site.'
