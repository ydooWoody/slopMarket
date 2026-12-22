// Openplanet's string conversions stop at NUL. Hash the package as raw bytes.
// SHA-256, FIPS 180-4, with a 16 MiB input limit enforced by FileDigest.
const uint[] roundK = {
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};

uint RotR(uint x, uint n) { return (x >> n) | (x << (32 - n)); }

string HashBytes(MemoryBuffer@ data, uint size, bool cooperative) {
    uint[] h = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
    uint[] w(64);
    uint blocks = (size + 72) / 64;
    for (uint block = 0; block < blocks; block++) {
        if (cooperative && block % 96 == 95) yield();
        for (uint i = 0; i < 16; i++) {
            uint word = 0;
            for (uint k = 0; k < 4; k++) {
                uint pos = 64 * block + 4 * i + k;
                uint octet = 0;
                if (pos < size) octet = data.ReadUInt8();
                else if (pos == size) octet = 128;
                word = (word << 8) | octet;
            }
            w[i] = word;
        }
        if (block + 1 == blocks) w[15] = size * 8;
        for (uint i = 16; i < 64; i++) {
            uint x = w[i-15], y = w[i-2];
            uint s0 = RotR(x,7) ^ RotR(x,18) ^ (x >> 3);
            uint s1 = RotR(y,17) ^ RotR(y,19) ^ (y >> 10);
            w[i] = w[i-16] + s0 + w[i-7] + s1;
        }
        uint a=h[0], b=h[1], c=h[2], d=h[3], e=h[4], f=h[5], g=h[6], z=h[7];
        for (uint i = 0; i < 64; i++) {
            uint u = RotR(e,6) ^ RotR(e,11) ^ RotR(e,25);
            uint t1 = z + u + ((e & f) ^ ((~e) & g)) + roundK[i] + w[i];
            uint v = RotR(a,2) ^ RotR(a,13) ^ RotR(a,22);
            uint t2 = v + ((a & b) ^ (a & c) ^ (b & c));
            z=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
        }
        h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=z;
    }
    string hex = "";
    for (uint i = 0; i < 8; i++) hex += Text::Format("%08x", h[i]);
    return hex;
}

