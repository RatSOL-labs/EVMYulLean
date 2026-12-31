-- Added by RatSOL-labs (2026-12-31): known answers for the C implementations of SHA-256 and keccak256
-- in `third_party`.
import EvmYul.FFI.ffi

/-- `n` bytes: 0, 1, …, 250, 0, 1, … -/
def input (n : Nat) : ByteArray := ⟨Array.ofFn fun i : Fin n => (i.val % 251).toUInt8⟩

def hex (b : ByteArray) : String :=
  let digit (n : Nat) := (Nat.digitChar n).toString
  b.data.foldl (init := "") fun s x => s ++ digit (x.toNat / 16) ++ digit (x.toNat % 16)

/-- Length of the input, its SHA-256 and its keccak256. The lengths are around the ends of the blocks of
the two functions, 64 and 136 bytes. The hashes were computed with Python's `hashlib` and with
Foundry's `cast keccak`, not with the code under test. -/
def answers : List (Nat × String × String) := [
  (0, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
    "c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470"),
  (1, "6e340b9cffb37a989ca544e6bb780a2c78901d3fb33738768511a30617afa01d",
    "bc36789e7a1e281436464229828f817d6612f7b477d66591ff96a9e064bcc98a"),
  (3, "ae4b3280e56e2faf83f414a6e3dabe9d5fbe18976544c05fed121accb85b53fc",
    "f84a97f1f0a956e738abd85c2e0a5026f8874e3ec09c8f012159dfeeaab2b156"),
  (55, "463eb28e72f82e0a96c0a4cc53690c571281131f672aa229e0d45ae59b598b59",
    "797f92d5e159d80a886c0a7802a255b475a1e8e473e8cf4345144824a2aee79c"),
  (56, "da2ae4d6b36748f2a318f23e7ab1dfdf45acdc9d049bd80e59de82a60895f562",
    "0d0bf4902a749dee22eae5f1b6e2b867ba696ce9be7632eba14315ac09bd1856"),
  (64, "fdeab9acf3710362bd2658cdc9a29e8f9c757fcf9811603a8c447cd1d9151108",
    "002030bde3d4cf89919649775cd71875c4d0ab1708a380e03fefc3a28aa24831"),
  (135, "6a053848cfe83c0fc8c8a81dd84f6b946c63193cd25cdd5dad45f08be8019e89",
    "cbdfd9dee5faad3818d6b06f95a219fd290b0e1706f6a82e5a595b9ce9faca62"),
  (136, "ffc555203945df4e81d75f316e4c25fdc0bc4e96412f4f469349eb716f001a7d",
    "7ce759f1ab7f9ce437719970c26b0a66ff11fe3e38e17df89cf5d29c7d7f807e"),
  (137, "81d45be06329d63a2d8a8599d445676933bea1678fc586795b4ecbb838d4d158",
    "ac73d4fae68b8453f764007c1a20ce95994187861f0c3227a3a8e99a73a3b1db"),
  (272, "203e449c69e4a01f652cd48b92e41363218897e4e0ee16223ab423c71a6edf36",
    "8e2476e65823b24d96ebe239f2c1534cdf763e689e2410c3b1cb0c74e6177bfc"),
  (1000, "4e4c294b331f7a2099a379bec34b9f9fc03dc46ab465d998f4d683da53487e6d",
    "af692982e84a5a9688359025660a7857cd28ee7c8d867cfa1677baf2e6d1f63b")]

-- Run this test via `lake exe hashTests`; it exits with 1 if a hash is wrong.
-- `#eval` cannot run it because the hash functions are foreign functions.
def main : IO UInt32 := do
  let mut failures : UInt32 := 0
  for (n, sha256, keccak256) in answers do
    for (name, actual, expected) in
        [("SHA-256", (ffi.SHA256 (input n)).toOption.map hex, sha256),
         ("keccak256", some (hex (ffi.KEC (input n))), keccak256)] do
      if actual == some expected then
        IO.println s!"{name} of {n} bytes: Success"
      else
        IO.println s!"{name} of {n} bytes: Failure, {actual} instead of {expected}"
        failures := failures + 1
  return if failures == 0 then 0 else 1
