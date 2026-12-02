# Gamlr Onchain  architecture

## Goals

Establishes boundaries for game-scoped identity, ownership, permissions, and data:

- one player identity can link multiple wallets;
- every game has its own namespace and owner;
- game operators receive permissions only for the game that granted them;
- player-owned profile/save references are distinct from game-attested progression;
- large files remain off-chain and are referenced by typed, versioned commitments;
- historical data is queryable in bounded pages where arrays are retained.

## Contracts

### GamlrPlayerIdentityRegistry

A player creates a bytes32 identity and becomes its owner. The owner proposes wallet links and ownership rotation, but the destination wallet must accept the association itself. Ownership rotation invalidates outstanding wallet-link proposals. The owner can cancel pending proposals and unlink wallets. The identity ID is not a real-world identity and must not encode personal information.

Wallet linking requires both identity-owner proposal and target-wallet acceptance, proving control of both wallets. It does not prove ownership of a third-party platform account. External account linking requires a separate provider/attestor integration and is not implemented here.

### GamlrGameRegistry

A game registers a metadata URI, content digest, schema version, and game version. The registering wallet owns the game. The owner can update metadata, transfer ownership, and grant/revoke operator capabilities (save, score, achievement, mission, playtime, and experience) independently.

An operator must pass two independent checks: the game owner grants a capability to the operator, and the player grants matching per-game/per-operator consent. Consent can only be granted for capabilities currently authorized by the game owner, and the player can revoke it. The game owner itself has all capabilities at the game-registry layer, but still needs player consent to mutate that player's game data. This is an authorization boundary, not an anti-cheat proof. Use multisig or a carefully managed operational wallet for production ownership; operator key rotation and granular capabilities remain follow-up work.

### GamlrGameDataRegistry

All game-specific data is keyed by gameId and playerId.

- Player wallet: can set their own game profile and save references.
- Operator with SAVE permission plus that player's explicit SAVE consent: can write save references for that player/game.
- Game operator with matching capability: can attest scores, achievements, missions, playtime, and XP.
- Save slots: use a stable bytes32 slot ID and append revisions rather than overwrite history.
- Achievements: unique per game/player/achievement ID.
- Missions: current state is updated by key; events preserve the transition history.
- Playtime: additive sessions use unique session IDs to prevent accidental replay of the same session commit.
- Scores: append-only records, queried with bounded pagination.

The contract does not claim that a game operator's statements are true. Competitive integrity requires a separate server trust model, evidence format, anti-cheat process, and appeals path.

## Deployment order

1. Deploy GamlrPlayerIdentityRegistry.
2. Deploy GamlrGameRegistry.
3. Deploy GamlrGameDataRegistry with both registry addresses.
4. Verify all deployed bytecode and constructor arguments.
5. Register a game and grant a dedicated operator wallet.
6. Create player identities and test player/operator permissions on a test network.

The contracts are intentionally not upgradeable. A future schema or behavior change should use a new deployment and explicit migration/adapter strategy rather than silently changing existing semantics.

## Storage reference format

Storage kinds are numeric constants:

| Kind | URI prefix | Notes |
|---|---|---|
| 1 | ipfs:// | Content-addressed; availability still requires pinning |
| 2 | ar:// | Arweave transaction reference |
| 3 | https:// | Mutable location; always verify the digest |

Each save reference stores a 32-byte digest, byte size, and schema version. The digest must be computed over the exact stored bytes using an algorithm agreed by the application. The contract does not enforce SHA-256 specifically; publish the algorithm in game metadata and replay manifests.

## Explicitly out of scope

- external account proof for Steam/Xbox/Discord;
- private social graph and following;
- chat, moderation, child-safety enforcement;
- storage upload/pinning and availability monitoring;
- replay serialization, signature verification, deterministic replay execution;
- ZK proofs, anti-cheat, tournament settlement, token/NFT economy;
- cross-chain identity resolution.

These should be separate modules with independent threat models. Public-chain state and events must never contain credentials, raw saves, private messages, or personal information.
