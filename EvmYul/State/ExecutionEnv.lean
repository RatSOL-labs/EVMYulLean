-- Modified by RatSOL-labs (2026-12-24): Yul code sees its bytes and data objects through `codeBytes`
-- and `dataObjects`.
-- Modified by RatSOL-labs (2026-12-28): `immutables`, the values of a contract's immutables.
import EvmYul.Wheels
import EvmYul.UInt256
import EvmYul.State.BlockHeader
import EvmYul.Maps.StorageMap
import EvmYul.Yul.Ast

namespace EvmYul

/--
A data object of the code being run, as Yul's `datasize` and `dataoffset` see it: `name` is the
object's name as a Yul string literal (the word that literal denotes: its bytes left-aligned),
`offset` is where the object starts in the code and `size` is its length in bytes.
-/
structure DataObject where
  name   : UInt256
  offset : UInt256
  size   : UInt256
  deriving BEq, Inhabited, Repr

/--
The execution envorinment `I` `ExecutionEnv`. Section 9.3.
- `codeOwner` `Iₐ`
- `sender`    `Iₒ`
- `source`    `Iₛ`
- `weiValue`  `Iᵥ`
- `calldata` `I_d`
- `code`      `I_b`
- `gasPrice`  `Iₚ`
- `header`    `I_H`
- `depth`     `Iₑ`
- `perm`      `I_w`

In Yul, `code` is the program (an AST), which has no bytes. `codeBytes` are the bytes that Yul's
`codesize`, `codecopy` and `datacopy` see, and `dataObjects` are the objects `datasize` and
`dataoffset` name. For a contract's creation code these are the creation bytecode followed by the
constructor arguments, and the objects compiled into it. Both are empty by default; EVM code reads
`code` and ignores them.

`immutables` are the values of the contract's immutables, by name (the word of the Yul string literal,
as in `DataObject`). In runtime code they are a part of the code: `loadimmutable` reads them, and a
name that is not there is 0, as the placeholder the compiler leaves in the bytecode. In creation code
they are the values `setimmutable` has set so far, for the runtime code that is about to be returned.
-/
structure ExecutionEnv (τ : OperationType) where
  codeOwner : AccountAddress
  sender    : AccountAddress
  source    : AccountAddress
  weiValue  : UInt256
  calldata : ByteArray
  code      : (Yul.Ast.contractCode τ)
  gasPrice  : ℕ
  header    : BlockHeader
  depth     : ℕ
  perm      : Bool
  blobVersionedHashes : List ByteArray
  codeBytes : ByteArray := .empty
  dataObjects : List DataObject := []
  immutables : Storage := ∅
  deriving BEq, Inhabited, Repr

def prevRandao {τ} (e : ExecutionEnv τ) : UInt256 :=
  e.header.prevRandao

def basefee {τ} (e : ExecutionEnv τ) : UInt256 :=
  .ofNat e.header.baseFeePerGas

def ExecutionEnv.getBlobGasprice {τ} (e : ExecutionEnv τ) : UInt256 :=
  .ofNat e.header.getBlobGasprice

def blobhash {τ} (e : ExecutionEnv τ) (i : UInt256) : UInt256 :=
  e.blobVersionedHashes[i.toNat]?.option ⟨0⟩
    (.ofNat ∘ fromByteArrayBigEndian)

end EvmYul
