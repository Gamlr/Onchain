# Replay package specification (draft v0.1)

This document is a design target, not an implemented replay pipeline.

## Objectives

A replay package should support byte-level integrity checks, attribution of submitted artifacts, deterministic re-execution where the game permits it, and independent review. These are separate properties and must not be conflated.

## Suggested archive layout

    replay/
      manifest.json
      events.ndjson
      checkpoints/
        00000000.bin
      signatures/
        player.sig
        server.sig
      proofs/
        event-root.json

The archive should use a documented canonical file ordering and deterministic compression settings. The package digest is computed over the final archive bytes. Avoid embedding personal data, access tokens, private chat, or unnecessary device identifiers.

## Manifest fields

The manifest should include:

- format identifier and format version;
- gameId and game version;
- event schema version;
- session ID and monotonic sequence;
- simulation tick range and tick rate;
- deterministic RNG algorithm and seed commitment;
- physics/runtime version and relevant configuration digest;
- canonical numeric representation policy;
- ordered event file digest and checkpoint digests;
- signer key identifiers and signature algorithm identifiers.

A seed may itself be sensitive or exploitable. Publish a commitment where disclosure would enable cheating, and define when/how the seed is revealed.

## Event encoding

NDJSON is convenient but not automatically canonical. Define UTF-8, newline rules, field ordering or canonical JSON, integer representation, event ordering, duplicate handling, and unknown-field behavior. Prefer integer/fixed-point simulation values where practical. Floating-point determinism across architectures must be demonstrated, not assumed.

Each event should include a session sequence and simulation tick. Wall-clock timestamps are metadata and must not define simulation order.

## Signatures and trust

- Player signature: proves that a key signed a particular digest; it does not prove the inputs were honestly generated.
- Server signature: attributes an attestation to a server key; it does not prove the server was honest.
- Merkle root: commits to a set/order of events; it does not prove those events are valid.
- On-chain digest: anchors a commitment; it does not validate gameplay or guarantee external storage availability.

For multiplayer, specify the authoritative simulation model, input ownership, server reconciliation, rollback behavior, and how conflicting client observations are handled.

## Verification pipeline

A future verifier should:

1. validate archive limits and reject path traversal, duplicate paths, and decompression bombs;
2. parse and validate the manifest against a versioned schema;
3. recompute all file digests and the package digest;
4. verify signatures against known keys and revocation/rotation policy;
5. validate event sequence, tick ordering, and checkpoint references;
6. execute a compatible deterministic simulation when available;
7. report integrity, attribution, and simulation results separately.

## Privacy and retention

Replay data can expose behavioral patterns and identifiers. Use explicit opt-in, data minimization, encryption for restricted payloads, key destruction/retention policies, and jurisdiction-aware controls. A public blockchain anchor cannot be erased; do not anchor sensitive plaintext or directly identifying metadata.
