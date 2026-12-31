# Third-party C code

The C implementations of SHA-256 and keccak256 that `EvmYul/FFI/ffi.c` calls. The files are unmodified copies, so a build does not download them, and one version of this package always compiles the same code.

| Directory | Copied from | Commit | License |
|---|---|---|---|
| `sha-2` | [amosnier/sha-2](https://github.com/amosnier/sha-2) | `565f65009bdd98267361b17d50cddd7c9beb3e6c` | Unlicense or 0BSD ([`LICENSE.md`](sha-2/LICENSE.md)) |
| `SHA3IUF` | [brainhub/SHA3IUF](https://github.com/brainhub/SHA3IUF) | `fc8504750a5c2174a1874094dd05e6a0d8797753` | MIT ([`LICENSE`](SHA3IUF/LICENSE)) |

Only the files that the build needs are here, with the licenses. To compare them with the originals:

```
git clone https://github.com/amosnier/sha-2 /tmp/sha-2
git -C /tmp/sha-2 checkout 565f65009bdd98267361b17d50cddd7c9beb3e6c
for f in sha-256.c sha-256.h LICENSE.md; do cmp /tmp/sha-2/$f third_party/sha-2/$f; done

git clone https://github.com/brainhub/SHA3IUF /tmp/SHA3IUF
git -C /tmp/SHA3IUF checkout fc8504750a5c2174a1874094dd05e6a0d8797753
for f in sha3.c sha3.h LICENSE; do cmp /tmp/SHA3IUF/$f third_party/SHA3IUF/$f; done
```

`lake exe hashTests` checks both functions against known answers. To take a newer version, read its changes, copy the files, update the commit in the table, and run the tests.
