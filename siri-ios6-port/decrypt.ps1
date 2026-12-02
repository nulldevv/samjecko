param([Parameter(Mandatory=$true)][string]$InputPath, [Parameter(Mandatory=$true)][string]$OutputPath, [Parameter(Mandatory=$true)][string]$KeyHex)
$code = @"
using System;
using System.IO;
using System.Security.Cryptography;

public class V2Fast {
    public static void Decrypt(string inputPath, string outputPath, string keyHex) {
        byte[] aesKey = new byte[16];
        byte[] hmacKey = new byte[20];
        for (int i = 0; i < 16; i++) aesKey[i] = Convert.ToByte(keyHex.Substring(i * 2, 2), 16);
        for (int i = 0; i < 20; i++) hmacKey[i] = Convert.ToByte(keyHex.Substring(32 + i * 2, 2), 16);

        using (FileStream inFs = File.OpenRead(inputPath))
        using (FileStream outFs = File.Create(outputPath)) {
            byte[] hdr = new byte[72];
            inFs.Read(hdr, 0, 72);
            int blockSize = (hdr[52] << 24) | (hdr[53] << 16) | (hdr[54] << 8) | hdr[55];
            long dataSize = 0;
            for (int i = 56; i < 64; i++) dataSize = (dataSize << 8) | hdr[i];
            long dataOffset = 0;
            for (int i = 64; i < 72; i++) dataOffset = (dataOffset << 8) | hdr[i];

            Console.WriteLine("DataSize: " + dataSize + ", BlockSize: " + blockSize + ", DataOffset: " + dataOffset);

            inFs.Seek(dataOffset, SeekOrigin.Begin);

            long totalBlocks = dataSize / blockSize;
            long rem = dataSize % blockSize;
            if (rem > 0) totalBlocks++;

            byte[] cipherBlock = new byte[blockSize];
            byte[] plainBlock = new byte[blockSize];
            byte[] chunkBytes = new byte[4];
            byte[] iv = new byte[16];

            using (HMACSHA1 hmac = new HMACSHA1(hmacKey))
            using (Aes aes = Aes.Create()) {
                aes.Key = aesKey;
                aes.Mode = CipherMode.CBC;
                aes.Padding = PaddingMode.None;

                long lastReport = 0;
                for (uint chunk = 0; chunk < totalBlocks; chunk++) {
                    int bytesToRead = (int)Math.Min((long)blockSize, dataSize - (long)chunk * blockSize);
                    int read = inFs.Read(cipherBlock, 0, blockSize);
                    if (read < blockSize) break;

                    chunkBytes[0] = (byte)(chunk >> 24);
                    chunkBytes[1] = (byte)(chunk >> 16);
                    chunkBytes[2] = (byte)(chunk >> 8);
                    chunkBytes[3] = (byte)(chunk);

                    byte[] hash = hmac.ComputeHash(chunkBytes);
                    Array.Copy(hash, 0, iv, 0, 16);

                    aes.IV = iv;
                    using (var d = aes.CreateDecryptor()) {
                        d.TransformBlock(cipherBlock, 0, blockSize, plainBlock, 0);
                    }

                    outFs.Write(plainBlock, 0, bytesToRead);

                    if (chunk - lastReport >= 200000) {
                        Console.WriteLine("Progress: " + (chunk * 100 / totalBlocks) + "%");
                        lastReport = chunk;
                    }
                }
            }
            Console.WriteLine("Decryption finished!");
        }
    }
}
"@

Add-Type -TypeDefinition $code
[V2Fast]::Decrypt($InputPath, $OutputPath, $KeyHex)
