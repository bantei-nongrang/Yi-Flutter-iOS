Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$source = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'Assets/logo.png'))
$left=$source.Width; $top=$source.Height; $right=-1; $bottom=-1
for ($y=0; $y -lt $source.Height; $y++) {
    for ($x=0; $x -lt $source.Width; $x++) {
        if ($source.GetPixel($x,$y).A -gt 0) {
            $left=[Math]::Min($left,$x); $right=[Math]::Max($right,$x)
            $top=[Math]::Min($top,$y); $bottom=[Math]::Max($bottom,$y)
        }
    }
}
if ($right -lt 0) { throw 'Empty logo' }
$width=$right-$left+1; $height=$bottom-$top+1
# 27% transparent margin per side; retain every source artwork pixel.
$size=[int][Math]::Ceiling([Math]::Max($width,$height)/0.46)
$canvas=New-Object System.Drawing.Bitmap($size,$size)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::Transparent)
$g.CompositingMode=[System.Drawing.Drawing2D.CompositingMode]::SourceCopy
$offsetX=[int][Math]::Floor(($size-$width)/2)-$left
$offsetY=[int][Math]::Floor(($size-$height)/2)-$top
$g.DrawImageUnscaled($source,$offsetX,$offsetY)
$g.Dispose()
# Android's safe circle has radius one third of the square canvas width.
if ([Math]::Sqrt($width*$width+$height*$height)/2 -gt $size/3) { throw 'Outside safe area' }
$outputDir=Join-Path $root 'android/app/src/main/res/drawable-nodpi'
New-Item -ItemType Directory -Force $outputDir | Out-Null
$canvas.Save((Join-Path $outputDir 'yi_splash_padded.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$canvas.Dispose(); $source.Dispose()
Write-Output "Generated ${size}x${size} transparent asset; artwork ${width}x${height}; safe circle verified."
