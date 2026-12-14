# `EQUIV` in logical expressions is dropped by the transpiler

**Component:** `@abaplint/transpiler` (bundled in `@abaplint/transpiler-cli`) · **Versions:** 2.15.1 and 2.15.2,
source commit [`99b53378`](https://github.com/abaplint/transpiler/commit/99b53378); the code is unchanged on `main` at
[`bb1f2b90`](https://github.com/abaplint/transpiler/commit/bb1f2b90).

## Summary

The Boolean operator `EQUIV` (ABAP 7.40+) is accepted by the abaplint parser, but the transpiler omits it from the
generated JavaScript. `IF a = 1 EQUIV b = 1.` becomes

```js
if (abap.compare.eq(a, abap.IntegerFactory.get(1))abap.compare.eq(b, abap.IntegerFactory.get(1))) {
```

which is not valid JavaScript: loading the class fails with `SyntaxError: Unexpected identifier 'abap'`, so every
method of the class is unusable, not only the one using `EQUIV`.

## Reproduce

```sh
npm ci
npm test        # exits 1 while the bug is present
```

[`src/zcl_ki3_repro.clas.abap`](src/zcl_ki3_repro.clas.abap):

| Case | ABAP | Expected (SAP) | Actual |
|---|---|---|---|
| truth table | `IF iv_a = 1 EQUIV iv_b = 1.` for (0,0) (0,1) (1,0) (1,1) | `00:X 01: 10: 11:X` | `SyntaxError` when loading the class |
| precedence | `IF lv_a = 1 AND lv_b = 1 EQUIV lv_c = 1 OR lv_d = 1.` with a=1, b=0, c=0, d=1 | `false` | same |
| with `NOT` | `xsdbool( NOT lv_a = 1 EQUIV lv_b = 1 )` with a=0, b=1 | `X` | same |

Semantics as described in the ABAP keyword documentation for Boolean operators
([`EQUIV`](https://help.sap.com/doc/abapdocu_latest_index_htm/latest/en-US/index.htm?file=abapequiv.htm); please
double-check against your release, the page could not be retrieved while writing this):
`log_exp1 EQUIV log_exp2` is true when both operands have the same truth value. `EQUIV` binds weaker than `AND`
and `OR` (precedence `NOT` > `AND` > `OR` > `EQUIV`), so `a AND b EQUIV c OR d` is `( a AND b ) EQUIV ( c OR d )`.
As far as I know, only two operands may be joined by `EQUIV` per parenthesis level; abaplint accepts chains such
as `a EQUIV b EQUIV c`, which the fix below evaluates left to right.

## Root cause

[`packages/transpiler/src/expressions/cond.ts`, lines 11–21](https://github.com/abaplint/transpiler/blob/99b53378/packages/transpiler/src/expressions/cond.ts#L11-L21):

```ts
for (const c of node.getChildren()) {
  if (c.get() instanceof Expressions.Compare || c.get() instanceof Expressions.CondSub) {
    ret.appendChunk(traversal.traverse(c));
  } else if (c instanceof Nodes.TokenNode && c.getFirstToken().getStr().toUpperCase() === "OR") {
    ret.append(" || ", c, traversal);
  } else if (c instanceof Nodes.TokenNode && c.getFirstToken().getStr().toUpperCase() === "AND") {
    ret.append(" && ", c, traversal);
  }
}
```

In the abaplint syntax tree, `EQUIV` is a token among the children of `Cond`, next to `AND` and `OR`. The loop has no
branch for it, so the token is silently skipped. Simply emitting `===` in place would be wrong, because `===`
binds tighter than `&&` and `||` in JavaScript, while `EQUIV` binds weaker than `AND` and `OR` in ABAP.

## Fix

[`fix/0001-fix-transpiler-support-EQUIV-in-logical-expressions.patch`](fix/) (`git am` on `abaplint/transpiler`
at `99b53378`; also applies cleanly to `bb1f2b90`) splits the children of `Cond` at each `EQUIV` token, transpiles
each part as before, and joins the parenthesised parts with `===`:

```ts
const operands: Chunk[] = [new Chunk()];
const equivTokens: Nodes.TokenNode[] = [];
for (const c of node.getChildren()) {
  const current = operands[operands.length - 1];
  // Compare / CondSub / OR / AND as before, appended to `current`
  // EQUIV: remember the token and start a new operand
}
if (operands.length === 1) return operands[0];   // unchanged output without EQUIV
// "(op1) === (op2)"
```

`abap.compare.*` returns JavaScript booleans, so `===` compares truth values. Without `EQUIV` the generated code is
byte-for-byte unchanged. The patch adds three tests to `test/statements/if.ts` (truth table, precedence,
`NOT … EQUIV` inside `xsdbool( )`). The three new tests fail without the change and pass with it; the full test
suite has the same failures before and after the change (2803 passing, 296 failing in tests that need a
database or network in the local environment).

To check the same change against the published package:

```sh
npm run verify-fix   # patches the bundled transpiler in node_modules, runs the reproduction, reverts the patch
```

## Workaround

Without the fix, rewrite `a EQUIV b` as `xsdbool( a ) = xsdbool( b )`, or as `( a AND b ) OR ( NOT a AND NOT b )`.
