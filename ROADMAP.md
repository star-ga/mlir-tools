# Roadmap

MLIR Tools supplies pinned `mlir-opt` and `mlir-translate` builds for the optional MLIR backend of the MIND compiler (`mindc`). Each new release comes from a pinned LLVM source release by one script. This file lists the planned work of this repository. The README states what exists today.

## Pinned tool releases for the level gate (2026-12-01)

Status: Proposed; implementation and validation pending.

Based on recent research. Documentation only. No code of this section exists. No performance claim. Existing release steps and pins do not change. The native backend needs nothing from this repository.

### Pinned and checksum-verified tool releases for the level gate (2026-12-01)

Status: Proposed; implementation and validation pending.

It follows the entries "Determinism and optimizer gate pack (2026-12-01)" and "Float fusion policy and bit-equal function versions (2026-12-01)" of the compiler roadmap (2026-12-01).

Owned work: this repository publishes one release for each LLVM line that the compiler CI tests. The compiler CI tests the LLVM 23 and LLVM 20 lines. `versions.txt` pins 23.1.3 and 20.1.8 for these lines. Neither pinned version has a release asset today, and the two earlier releases have no checksum file. Each release holds the archive of each of the five platforms and one `SHA256SUMS` file that lists every archive. Each release also holds the build provenance record. The workflow already writes the `SHA256SUMS` file and the provenance record. The level gate of the compiler entry "Determinism and optimizer gate pack (2026-12-01)" runs the MLIR path. It can pin each tested line by version and by its `SHA256SUMS` entry. That entry does not state this pin today. A new LLVM line becomes a tested pin only after the emitted-code check of the compiler runs with the tools of that line. That check finds no fused instruction in a program that does not call the named fused operation. The two earlier releases and their known defects stay as the README documents them. No entry claims that an archive rebuilds to the same bytes.

Acceptance: a release exists for 23.1.3 and for 20.1.8, each with five archives and one `SHA256SUMS` file. A clean machine passes `sha256sum -c` on each archive and passes the provenance check. A copy of one archive with one changed byte fails both checks (positive control). The unchanged archives pass both checks (negative control). The pin rule refuses a new pin when the check corpus holds a planted fused instruction. The tools of this repository run on CPU only. This repository ships no tool for GPU, TPU or NPU, so those substrates stay UNVERIFIED here.
