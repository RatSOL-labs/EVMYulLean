-- Modified by RatSOL-labs (2026-12-24): `dataObjectOp`, Yul's `datasize` and `dataoffset`.
-- Modified by RatSOL-labs (2026-12-28): `setImmutableOp` and `loadImmutableOp`.
import EvmYul.Yul.State
import EvmYul.Yul.Exception
import EvmYul.Yul.StateOps
import EvmYul.SharedStateOps

import EvmYul.UInt256

import EvmYul.Wheels

namespace EvmYul

namespace Yul

open Lean Parser

set_option autoImplicit true

def Transformer := Yul.State → List Literal → Except Yul.Exception (Yul.State × Option Literal)

def execUnOp (f : Primop.Unary) : Transformer
  | s, [a] => .ok (s, f a)
  | _, _   => throw .InvalidArguments

def execBinOp (f : Primop.Binary) : Transformer
  | s, [a, b] => .ok (s, f a b)
  | _, _      => throw .InvalidArguments

def execTriOp (f : Primop.Ternary) : Transformer
  | s, [a, b, c] => .ok (s, f a b c)
  | _, _         => throw .InvalidArguments

def execQuadOp (f : Primop.Quaternary) : Transformer
  | s, [a, b, c, d] => .ok (s, f a b c d)
  | _, _            => throw .InvalidArguments

def executionEnvOp (op : ExecutionEnv .Yul → UInt256) : Transformer :=
  λ yulState _ ↦ .ok (yulState, .some <| op yulState.executionEnv)

def unaryExecutionEnvOp (op : ExecutionEnv .Yul → UInt256 → UInt256) : Transformer :=
  λ yulState lits ↦
    match lits with
    | [a] => .ok (yulState, .some <| op yulState.executionEnv a)
    | _ => .error .InvalidArguments

/-- `datasize(name)` and `dataoffset(name)`: `field` of the data object called `name` in
`executionEnv.dataObjects`. Valid Yul only names objects that exist, so a name that is not there is
`InvalidArguments`. -/
def dataObjectOp (field : DataObject → UInt256) : Transformer :=
  λ yulState lits ↦
    match lits with
    | [name] =>
      match yulState.executionEnv.dataObjects.find? (fun d => decide (d.name = name)) with
      | some d => .ok (yulState, .some <| field d)
      | none => .error .InvalidArguments
    | _ => .error .InvalidArguments

/-- `setimmutable(offset, name, value)`: the immutable `name` has the value `value` in the runtime code
that creation code has copied to memory at `offset`.

The value is kept in `executionEnv.immutables`, and memory is left as it is. On the EVM the value is
written over the placeholders of `name` in that code, so the bytes the creation code then returns
differ from the ones here in the placeholders only: they are the runtime code and its immutables in
one. Code that reads its copy of the runtime code after `setimmutable` would see the difference; the
code `solc` writes returns it right away. -/
def setImmutableOp : Transformer :=
  λ yulState lits ↦
    match lits with
    | [_, name, value] =>
      let s := yulState.toSharedState
      let env := { s.executionEnv with immutables := s.executionEnv.immutables.insert name value }
      .ok (yulState.setSharedState { s with executionEnv := env }, none)
    | _ => .error .InvalidArguments

/-- `loadimmutable(name)`: the value of the immutable `name`, 0 if it has none. -/
def loadImmutableOp : Transformer :=
  λ yulState lits ↦
    match lits with
    | [name] => .ok (yulState, .some <| (yulState.executionEnv.immutables.find? name).getD (.ofNat 0))
    | _ => .error .InvalidArguments

def machineStateOp (op : MachineState → UInt256) : Transformer :=
  λ yulState _ ↦ .ok (yulState, .some <| op yulState.toMachineState)

def binaryMachineStateOp
  (op : MachineState → UInt256 → UInt256 → MachineState) : Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b] =>
      let mState' := op yulState.toMachineState a b
      let yulState' := yulState.setMachineState mState'
      .ok <| (yulState', none)
    | _ => .error .InvalidArguments

def binaryMachineStateOp'
  (op : MachineState → UInt256 → UInt256 → UInt256 × MachineState) : Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b] =>
      let (val, mState') := op yulState.toMachineState a b
      let yulState' := yulState.setMachineState mState'
      .ok <| (yulState', some val)
    | _ => .error .InvalidArguments

def ternaryMachineStateOp
  (op : MachineState → UInt256 → UInt256 → UInt256 → MachineState) : Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b, c] =>
      let mState' := op yulState.toMachineState a b c
      let yulState' := yulState.setMachineState mState'
      .ok <| (yulState', none)
    | _ => .error .InvalidArguments

def binaryStateOp
  (op : EvmYul.State .Yul → UInt256 → UInt256 → EvmYul.State .Yul) : Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b] =>
      let state' := op yulState.toState a b
      let yulState' := yulState.setState state'
      .ok <| (yulState', none)
    | _ => .error .InvalidArguments

def stateOp (op : EvmYul.State .Yul → UInt256) : Transformer :=
  λ yulState _ ↦ .ok (yulState, .some <| op yulState.toState)

def unaryStateOp (op : EvmYul.State .Yul → UInt256 → EvmYul.State .Yul × UInt256) : Transformer :=
  λ yulState lits ↦
      match lits with
        | [lit] =>
          let (state', b) := op yulState.toState lit
          let yulState' :=
            yulState.setSharedState { yulState.toSharedState with toState := state' }
          .ok (yulState', some b)
        | _ => .error .InvalidArguments

def ternaryCopyOp (op : SharedState .Yul → UInt256 → UInt256 → UInt256 → SharedState .Yul) :
  Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b, c] =>
      let sState' := op yulState.toSharedState a b c
      let yulState' := yulState.setSharedState sState'
      .ok (yulState', none)
    | _ => .error .InvalidArguments

def quaternaryCopyOp
  (op : SharedState .Yul → UInt256 → UInt256 → UInt256 → UInt256 → SharedState .Yul) :
  Transformer
:= λ yulState lits ↦
  match lits with
    | [a, b, c, d] =>
      let sState' := op yulState.toSharedState a b c d
      let yulState' := yulState.setSharedState sState'
      .ok (yulState', none)
    | _ => .error .InvalidArguments

private def yulLogOp (yulState : State) (a b : UInt256) (t : Array UInt256) : State × Option Literal :=
  let sharedState' := SharedState.logOp a b t yulState.toSharedState
  ( yulState.setSharedState sharedState'
  , none
  )

def log0Op : Transformer :=
  λ yulState lits ↦
    match lits with
      | [a, b] =>
        .ok <| yulLogOp yulState a b #[]
      | _ => .ok (yulState, none)

def log1Op : Transformer :=
  λ yulState lits ↦
    match lits with
      | [a, b, c] =>
        .ok <| yulLogOp yulState a b #[c]
      | _ => .ok (yulState, none)

def log2Op : Transformer :=
  λ yulState lits ↦
    match lits with
      | [a, b, c, d] =>
        .ok <| yulLogOp yulState a b #[c, d]
      | _ => .ok (yulState, none)

def log3Op : Transformer :=
  λ yulState lits ↦
    match lits with
      | [a, b, c, d, e] =>
        .ok <| yulLogOp yulState a b #[c, d, e]
      | _ => .ok (yulState, none)

def log4Op : Transformer :=
  λ yulState lits ↦
    match lits with
      | [a, b, c, d, e, f] =>
        .ok <| yulLogOp yulState a b #[c, d, e, f]
      | _ => .ok (yulState, none)

end Yul

end EvmYul
