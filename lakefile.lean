-- Modified by RatSOL-labs (2026-12-20): ported to Lean and Mathlib v4.37.1. See README.md (fork notice).
-- Modified by RatSOL-labs (2026-12-24): only `conform` fetches the EthereumTests submodule, in this
-- package's directory.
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

def cloneWithCache (pkg : NPackage _package.name) (dirname url : String) : FetchM (Job GitRepo) := do
  let repoDir : GitRepo := ⟨pkg.dir / dirname⟩
  if !(← repoDir.dir.pathExists) then dbg_trace s!"Cloning: {url}"; GitRepo.clone url repoDir
  return pure repoDir

target cloneSha2 pkg : GitRepo := cloneWithCache pkg "sha2" "https://github.com/amosnier/sha-2.git"

target cloneKeccak256 pkg : GitRepo := cloneWithCache pkg "keccak256" "https://github.com/brainhub/SHA3IUF.git"

def hash256CDir (hash256repo : GitRepo) : FilePath :=
  hash256repo.dir

abbrev compiler := "cc"

target ffi.o pkg : FilePath := do
  let sha2 ← (←cloneSha2.fetch).await
  let keccak256 ← (←cloneKeccak256.fetch).await
  let oFile := pkg.buildDir / "ffi.o"
  let srcJob ← inputTextFile <| pkg.dir / "EvmYul" / "FFI" / "ffi.c"
  let weakArgs := #[
    "-I", (← getLeanIncludeDir).toString,
    "-I", sha2.dir.toString,
    "-I", keccak256.dir.toString
  ]
  buildO oFile srcJob weakArgs #["-fPIC"] compiler getLeanTrace

def buildFFILib (pkg : Package) (repo : GitRepo) (fileName : String) : FetchM (Job FilePath) := do
  let srcJob ← inputTextFile $ repo.dir / fileName |>.addExtension "c"
  let oFile := pkg.buildDir / fileName |>.addExtension "o"
  let includeArgs := #["-I", repo.dir.toString]
  let weakArgs := includeArgs
  buildO oFile srcJob weakArgs #["-fPIC"] compiler getLeanTrace

def buildSha256Obj (pkg : Package) (fileName : String) := do
  buildFFILib pkg (← (←cloneSha2.fetch).await).1 fileName

def buildKeccak256Obj (pkg : Package) (fileName : String) := do
  buildFFILib pkg (← (←cloneKeccak256.fetch).await).1 fileName

extern_lib libleanffi pkg := do
  -- In the static lib we include:
  -- the `sha-256` library itself
  let sha256O ← buildSha256Obj pkg "sha-256"
  let keccak256 ← buildKeccak256Obj pkg "sha3"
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
