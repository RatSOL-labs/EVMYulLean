-- Modified by RatSOL-labs (2026-12-20): ported to Lean and Mathlib v4.37.1. See README.md (fork notice).
-- Modified by RatSOL-labs (2026-12-24): only `conform` fetches the EthereumTests submodule, in this
-- package's directory.
-- Modified by RatSOL-labs (2026-12-31): the C code of SHA-256 and keccak256 is in `third_party` instead
-- of being cloned by the build; `hashTests` was added.
import Lake
open Lake DSL System

-- `Batteries.RBMap` moved out of Batteries into batteries-recycling (namespace `RBTree`).
-- Pinned to the last commit on Lean v4.37.0 before it moved to v4.38.0-rc1.
require «batteries-recycling» from git
  "https://github.com/leanprover-community/batteries-recycling"@"77405764ee0ab7a3b067261c03a6d0d804646318"

-- Mathlib comes last so that its pinned versions of shared dependencies (Batteries) win.
require mathlib from git
  "https://github.com/leanprover-community/mathlib4.git"@"v4.37.1"

package «evmyul» {
  moreLeanArgs := #["-DautoImplicit=false"]
  moreServerOptions := #[⟨`autoImplicit, false⟩]
  -- The sources do not use the module system yet; without this, Lake warns once per Mathlib import
  -- in every module, which makes build traces hundreds of megabytes each.
  allowNonModules := true
}

-- SHA-256 and keccak256 in C, copied from their repositories at fixed commits (`third_party/README.md`),
-- so that every build of one version of this package compiles the same code.
def sha2Dir (pkg : Package) : FilePath := pkg.dir / "third_party" / "sha-2"

def keccak256Dir (pkg : Package) : FilePath := pkg.dir / "third_party" / "SHA3IUF"

abbrev compiler := "cc"

/-- Compiles one C file. It is compiled again when it, or one of the `headers`, changes. -/
def buildFFIObj (pkg : Package) (src : FilePath) (headers includeDirs : Array FilePath) :
    FetchM (Job FilePath) := do
  let some name := src.fileStem | error s!"no file name: {src}"
  let srcJob ← inputTextFile src
  let weakArgs := includeDirs.foldl (init := #[]) fun args dir => args ++ #["-I", dir.toString]
  buildO (pkg.buildDir / s!"{name}.o") srcJob weakArgs #["-fPIC"] compiler do
    addLeanTrace
    for header in headers do
      addTrace (← computeTrace (TextFilePath.mk header))
    return .nil

target ffi.o pkg : FilePath := do
  buildFFIObj pkg (pkg.dir / "EvmYul" / "FFI" / "ffi.c")
    #[sha2Dir pkg / "sha-256.h", keccak256Dir pkg / "sha3.h"]
    #[← getLeanIncludeDir, sha2Dir pkg, keccak256Dir pkg]

extern_lib libleanffi pkg := do
  -- In the static lib we include:
  -- the `sha-256` library itself
  let sha256O ← buildFFIObj pkg (sha2Dir pkg / "sha-256.c") #[sha2Dir pkg / "sha-256.h"] #[]
  -- and the keccak256 one
  let keccak256 ← buildFFIObj pkg (keccak256Dir pkg / "sha3.c") #[keccak256Dir pkg / "sha3.h"] #[]
  -- our own `ffi.c`
  let ffiO ← ffi.o.fetch

  let name := nameToStaticLib "leanffi"
  buildStaticLib (pkg.staticLibDir / name) #[sha256O, keccak256, ffiO]

-- The Ethereum tests that `conform` reads. Only `conform` needs this target, so building the
-- library, or a package that requires this one, does not touch the submodule.
target ethereumTests pkg : Unit := do
  -- Git leaves an uninitialized submodule as an empty directory, so look for its `.git` file.
  -- Both the path and the directory git runs in are the package's, not the working directory.
  if !(← (pkg.dir / "EthereumTests" / ".git").pathExists) then
    dbg_trace s!"Cloning EthereumTests into a submodule."
    discard <| IO.Process.run {
      cmd := "git", args := #["submodule", "update", "--init", "--depth", "1", "EthereumTests"],
      cwd := pkg.dir }
  return pure ()

lean_lib «Conform»

@[default_target]
lean_lib «EvmYul»

@[test_driver]
lean_exe «conform» where
  root := `Conform.Main
  needs := #[ethereumTests]

lean_exe «yulSemanticsTests» where
  root := `EvmYul.Yul.YulSemanticsTests.Main

lean_exe «hashTests» where
  root := `EvmYul.FFI.HashTests
