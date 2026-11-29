# asm-format

Whitespace formatter for the ACME (6502 / C64) assembler sources in this repo.
It only ever moves whitespace — it never changes a token, so reassembling a
formatted source produces a byte-identical `.prg`.

## Rules

1. **Labels start at column 0** — `name:` / `.name:` are never indented.
2. **Label definitions start at column 0** — `name = value` and `* = value` are
   never indented.
3. **Assignment `=` is single-spaced** — `a = b`.
   * comparison operators `==`, `!=`, `<>`, `<=`, `>=` are left alone
   * `;` comments and `"..."` / `'...'` literals are never touched, so
     `vicScreenControl1Register = $d011  ; bits 0-2 = y scroll` keeps both the
     comment padding and the `=` inside the comment
4. **Instruction indentation is preserved** — the 2- or 4-space indent of
   mnemonics, directives and comment lines stays exactly as written.

Line endings (LF / CRLF) and a missing final newline are preserved.

## Build

```sh
cabal build                                     # or:
ghc -O1 -o asm-format tools/asm-format/Main.hs  # plain ghc, no dependencies
```

## Use

```sh
# reformat in place
asm-format $(git ls-files '*.asm')

# CI: fail if anything is unformatted, without writing
asm-format --check $(git ls-files '*.asm')

# single file through a pipe
asm-format - < main.asm > main.asm.new
```

## Verified against this repo

* formatting the sources of `fa9039f` reproduces the committed `Ai reformatting`
  (c2a8323) byte for byte, for all 17 `.asm` files
* running it twice changes nothing (idempotent), and `--check` exits 0 on the
  current tree
* ACME-built `.prg` files from formatted sources are byte-identical to the ones
  from the unformatted sources, for all 11 demos
