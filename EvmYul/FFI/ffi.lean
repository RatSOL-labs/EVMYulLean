-- Modified by RatSOL-labs (2026-12-20): `ByteArray.zeroes` is now a pure definition (still `@[extern]`,
-- so compiled code keeps the C implementation) and `ByteArray.zeroesNat` was added, so the Lean kernel
-- can reason about zero padding. See README.md (fork notice).
namespace ffi

@[extern "sha256"]
opaque sha256 (input : @& ByteArray) (len : USize) : ByteArray

def SHA256 (d : ByteArray) : Except String ByteArray :=
  pure <| sha256 d d.size.toUSize

@[extern "blake2compressb64"]
opaque BLAKE2Compress (input : @& ByteArray) : ByteArray

def BLAKE2 (d : ByteArray) : Except String ByteArray := do
  if d.size != 213                    then throw "error"
  if d[212]! ∉ [0, 1].map Nat.toUInt8 then throw "error"
  return BLAKE2Compress d

-- Pure definition for the kernel; compiled code still uses the C implementation.
@[extern "memset_zero"]
def ByteArray.zeroes (n : USize) : ByteArray := ⟨Array.replicate n.toNat 0⟩

-- Nat-indexed zero padding, so the kernel never meets USize.
def ByteArray.zeroesNat (n : Nat) : ByteArray := ⟨Array.replicate n 0⟩

@[extern "keccak256"]
opaque keccak256 (input : @& ByteArray) (len : USize) : ByteArray

def KECCAK256 (d : ByteArray) : Except String ByteArray :=
  pure <| keccak256 d d.size.toUSize

def KEC (data : ByteArray) : ByteArray :=
  ffi.KECCAK256 data |>.toOption.getD .empty

end ffi
