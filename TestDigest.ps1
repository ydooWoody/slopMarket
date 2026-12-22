# Execute the arithmetic in Hash.as against Windows SHA-256 using a C# buffer adapter.
$ErrorActionPreference = 'Stop'
$source = Get-Content "$PSScriptRoot/plugin/Hash.as" -Raw
$source = $source.Replace('const uint[] roundK','static readonly uint[] roundK').Replace('uint RotR(', 'static uint RotR(').Replace('string HashBytes(MemoryBuffer@ data','public static string HashBytes(System.IO.BinaryReader data').Replace('uint[] w(64);','uint[] w = new uint[64];').Replace('yield();','{}').Replace('data.ReadUInt8()', 'data.ReadByte()').Replace('Text::Format("%08x", h[i])','h[i].ToString("x8")').Replace('uint n) { return','int n) { return')
Add-Type -TypeDefinition ("public class PackageDigest {" + $source + "}")
function Test-Digest([byte[]]$Bytes){
    $reader=[IO.BinaryReader]::new([IO.MemoryStream]::new($Bytes))
    try {
        $hash=[PackageDigest]::HashBytes($reader,$Bytes.Length,$false)
        $reader.BaseStream.Position=0
        if ($hash -ne (Get-FileHash -InputStream $reader.BaseStream -Algorithm SHA256).Hash) {throw "Hash mismatch for $($Bytes.Length) bytes"}
    } finally { $reader.Dispose() }
}
$random=[Random]::new(284)
foreach ($size in 0,1,5,55,56,57,63,64,65,118,119,120,127,128,129,100000) {
    $bytes=[byte[]]::new($size)
    $random.NextBytes($bytes)
    Test-Digest $bytes
}
Test-Digest ([IO.File]::ReadAllBytes("$PSScriptRoot/slopMarket.op"))
'PASS'
