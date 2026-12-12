$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$entries = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($entry in $entries) {
    $sourceImage = [System.Drawing.Image]::FromFile($entry.source)
    $targetImage = New-Object System.Drawing.Bitmap(600, 600)
    $graphics = [System.Drawing.Graphics]::FromImage($targetImage)
    try {
        $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $graphics.DrawImage($sourceImage, 0, 0, 600, 600)
        $destination = Join-Path $PSScriptRoot $entry.filename
        $targetImage.Save($destination, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $graphics.Dispose()
        $targetImage.Dispose()
        $sourceImage.Dispose()
    }
    $verification = [System.Drawing.Image]::FromFile($destination)
    try { Write-Output ($entry.filename + ': ' + $verification.Width + 'x' + $verification.Height) } finally { $verification.Dispose() }
}
$pngFiles = @($entries | ForEach-Object { Join-Path $PSScriptRoot $_.filename })
Compress-Archive -LiteralPath $pngFiles -DestinationPath (Join-Path $PSScriptRoot 'mascot-4-variants-600.zip') -Force
