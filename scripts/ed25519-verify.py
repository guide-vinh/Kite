"""Verifies a Sparkle EdDSA (Ed25519) signature of a file with a public key, offline and without the keychain
(brief RELCHECK item 5: the feed probe checks the published zip against the SUPublicEDKey of the previous published
app). Pure Python standard library (RFC 8032, section 5.1.7, cofactorless check as in its reference code); no
third-party dependency, no network.

Usage:
  python3 -I scripts/ed25519-verify.py <public key, base64 (32 bytes)> <signature, base64 (64 bytes)> <file>
Prints "ed25519-verify: valid" and exits 0 when the signature of the whole file verifies; exit 1 when it does not
(or a key or signature is malformed), 2 on bad arguments or an unreadable file.
"""

import base64
import binascii
import hashlib
import sys

FIELD = 2**255 - 19
ORDER = 2**252 + 27742317777372353535851937790883648493
KEY_BYTES = 32
SIGNATURE_BYTES = 64
CHUNK_BYTES = 1 << 20


def inverse(value):
    return pow(value, FIELD - 2, FIELD)


CURVE_D = -121665 * inverse(121666) % FIELD
SQRT_MINUS_ONE = pow(2, (FIELD - 1) // 4, FIELD)
IDENTITY = (0, 1, 1, 0)


def point_add(first, second):
    a = (first[1] - first[0]) * (second[1] - second[0]) % FIELD
    b = (first[1] + first[0]) * (second[1] + second[0]) % FIELD
    c = 2 * first[3] * second[3] * CURVE_D % FIELD
    d = 2 * first[2] * second[2] % FIELD
    e, f, g, h = b - a, d - c, d + c, b + a
    return (e * f % FIELD, g * h % FIELD, f * g % FIELD, e * h % FIELD)


def point_multiply(scalar, point):
    result = IDENTITY
    while scalar > 0:
        if scalar & 1:
            result = point_add(result, point)
        point = point_add(point, point)
        scalar >>= 1
    return result


def points_equal(first, second):
    if (first[0] * second[2] - second[0] * first[2]) % FIELD:
        return False
    return (first[1] * second[2] - second[1] * first[2]) % FIELD == 0


def recover_x(y, sign):
    if y >= FIELD:
        return None
    x2 = (y * y - 1) * inverse(CURVE_D * y * y + 1) % FIELD
    if x2 == 0:
        return None if sign else 0
    x = pow(x2, (FIELD + 3) // 8, FIELD)
    if (x * x - x2) % FIELD:
        x = x * SQRT_MINUS_ONE % FIELD
    if (x * x - x2) % FIELD:
        return None
    if (x & 1) != sign:
        x = FIELD - x
    return x


def decompress(encoded):
    if len(encoded) != KEY_BYTES:
        return None
    y = int.from_bytes(encoded, "little")
    sign = y >> 255
    y &= (1 << 255) - 1
    x = recover_x(y, sign)
    return None if x is None else (x, y, 1, x * y % FIELD)


BASE_Y = 4 * inverse(5) % FIELD
BASE_X = recover_x(BASE_Y, 0)
BASE = (BASE_X, BASE_Y, 1, BASE_X * BASE_Y % FIELD)


def challenge(r_bytes, public_key, path):
    digest = hashlib.sha512()
    digest.update(r_bytes + public_key)
    with open(path, "rb") as stream:
        for chunk in iter(lambda: stream.read(CHUNK_BYTES), b""):
            digest.update(chunk)
    return int.from_bytes(digest.digest(), "little") % ORDER


def verify(public_key, signature, path):
    if len(public_key) != KEY_BYTES or len(signature) != SIGNATURE_BYTES:
        return False
    key_point = decompress(public_key)
    r_point = decompress(signature[:KEY_BYTES])
    if key_point is None or r_point is None:
        return False
    s = int.from_bytes(signature[KEY_BYTES:], "little")
    if s >= ORDER:
        return False
    h = challenge(signature[:KEY_BYTES], public_key, path)
    return points_equal(point_multiply(s, BASE), point_add(r_point, point_multiply(h, key_point)))


def decode(text, what):
    try:
        return base64.b64decode(text.strip(), validate=True)
    except (binascii.Error, ValueError):
        print(f"ed25519-verify: the {what} is not base64", file=sys.stderr)
        return None


def main(argv):
    if len(argv) != 4:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    public_key, signature = decode(argv[1], "public key"), decode(argv[2], "signature")
    if public_key is None or signature is None:
        return 1
    try:
        valid = verify(public_key, signature, argv[3])
    except OSError as error:
        print(f"ed25519-verify: cannot read {argv[3]}: {error}", file=sys.stderr)
        return 2
    if not valid:
        print(f"ed25519-verify: the signature of {argv[3]} does not verify with that public key", file=sys.stderr)
        return 1
    print("ed25519-verify: valid")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
