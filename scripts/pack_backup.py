"""Empacota e criptografa o backup do BSL CRM (formato lido por BackupRestore.swift).

Arquivo de texto claro (BSLPK1):  "BSLPK1" + entradas [u16 tamNome][nome][u64 tam][bytes] ... + u16 0
Arquivo cifrado (BSLENC1): "BSLENC1\0" + salt(16) + u32 chunk + u64 total + u32 nChunks,
depois cada pedaço: AES-256-GCM(texto) + tag(16); nonce = 4 zeros + u64 BE índice; AAD = 1 byte (1 = último).
Chave = HKDF-SHA256(código normalizado, salt, "bslcrm-backup-v1").
"""
import hashlib, json, os, secrets, struct, sys
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives import hashes

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
CHUNK = 1 << 20
PART = 45 * 1024 * 1024

def normalize(code): return "".join(c for c in code.upper() if c.isalnum())

def key_for(code, salt):
    return HKDF(algorithm=hashes.SHA256(), length=32, salt=salt, info=b"bslcrm-backup-v1").derive(normalize(code).encode())

def build_plain(src, dst):
    with open(dst, "wb") as out:
        out.write(b"BSLPK1")
        entries = [("data.json", os.path.join(src, "data.json"))]
        for f in sorted(os.listdir(os.path.join(src, "media"))):
            entries.append(("media/" + f, os.path.join(src, "media", f)))
        for name, path in entries:
            n = name.encode()
            out.write(struct.pack(">H", len(n)) + n + struct.pack(">Q", os.path.getsize(path)))
            with open(path, "rb") as fh:
                while b := fh.read(CHUNK): out.write(b)
        out.write(struct.pack(">H", 0))

def encrypt(plain, enc, code):
    salt = secrets.token_bytes(16)
    total = os.path.getsize(plain)
    n = (total + CHUNK - 1) // CHUNK
    aes = AESGCM(key_for(code, salt))
    with open(plain, "rb") as fi, open(enc, "wb") as fo:
        fo.write(b"BSLENC1\0" + salt + struct.pack(">IQI", CHUNK, total, n))
        for i in range(n):
            block = fi.read(CHUNK)
            fo.write(aes.encrypt(b"\0\0\0\0" + struct.pack(">Q", i), block, bytes([1 if i == n - 1 else 0])))

def decrypt(enc, plain, code):
    with open(enc, "rb") as fi, open(plain, "wb") as fo:
        head = fi.read(8 + 16 + 16)
        assert head[:8] == b"BSLENC1\0"
        salt = head[8:24]; chunk, total, n = struct.unpack(">IQI", head[24:40])
        aes = AESGCM(key_for(code, salt)); left = total
        for i in range(n):
            size = min(chunk, left)
            fo.write(aes.decrypt(b"\0\0\0\0" + struct.pack(">Q", i), fi.read(size + 16), bytes([1 if i == n - 1 else 0])))
            left -= size

def split(enc, outdir, label):
    os.makedirs(outdir, exist_ok=True)
    parts = []
    with open(enc, "rb") as fi:
        i = 0
        while b := fi.read(PART):
            name = f"bsl-backup.{i:03d}"
            open(os.path.join(outdir, name), "wb").write(b)
            parts.append({"file": name, "size": len(b), "sha256": hashlib.sha256(b).hexdigest()})
            i += 1
    manifest = {"version": 1, "id": secrets.token_hex(6), "label": label, "parts": parts}
    json.dump(manifest, open(os.path.join(outdir, "manifest.json"), "w"), ensure_ascii=False, indent=2)
    return manifest

if __name__ == "__main__":
    src, work, outdir, label = sys.argv[1:5]
    code = "".join(secrets.choice(ALPHABET) for _ in range(20))
    pretty = "-".join(code[i:i + 5] for i in range(0, 20, 5))
    os.makedirs(work, exist_ok=True)
    plain, enc = os.path.join(work, "plain.bin"), os.path.join(work, "enc.bin")
    build_plain(src, plain); encrypt(plain, enc, code)
    check = os.path.join(work, "check.bin"); decrypt(enc, check, pretty.lower())
    assert hashlib.sha256(open(check, "rb").read()).digest() == hashlib.sha256(open(plain, "rb").read()).digest()
    os.remove(check)
    m = split(enc, outdir, label)
    open(os.path.join(work, "CODE.txt"), "w").write(pretty + "\n")
    print("partes", len(m["parts"]), "bytes", sum(p["size"] for p in m["parts"]))
