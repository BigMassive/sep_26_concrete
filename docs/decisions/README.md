# Architecture decision records

Add one Markdown file per decision, e.g. `0001-runtime.md`.

Suggested template:

```markdown
# ADR NNNN: Title

- Status: proposed | accepted | superseded
- Date:

## Context

## Decision

## Consequences
```

| ADR | Title | Status |
|-----|-------|--------|
| [0001](0001-lab-toolchain.md) | Lab toolchain — Docker Compose + Godot (OSS) | accepted |
| [0002](0002-ipfs-iota-did.md) | Stock IPFS + IOTA, DID naming, TCP/IP then RINA | accepted |
| [0003](0003-runtime-beam.md) | Runtime — Elixir / Erlang (BEAM) | accepted |
| [0004](0004-world-state-supervisor.md) | World state, lab supervisor, Godot veneer | accepted |
| [0005](0005-bootstrap-capability.md) | Bootstrap capability — first user on first node | accepted |
| [0006](0006-lab-did-until-iota-identity.md) | Interim lab DID until IOTA Identity publish | superseded by 0007 |
| [0007](0007-iota-did-head-authority.md) | IOTA Identity is name → head authority; OTP is executor / cache | accepted |
| [0008](0008-user-crypto-identity.md) | User cryptographic identity — external seed; ML-DSA-87 pubkey as truth | accepted |
| [0009](0009-godot-scenario-worlds.md) | Godot scenario worlds — first-person veneer, node console, playbook bots | accepted |
| [0010](0010-one-iota-instance-one-cot.md) | One IOTA instance, one Circle of Trust | accepted |
| [0011](0011-wendy-link-objects.md) | Shared commit, versioned data, Wendy-link objects | accepted |
| [0012](0012-issuance-is-inventory.md) | Issuance document is inventory; W0 and login bind a principal | accepted |
| [0013](0013-chain-is-the-copy.md) | Chain is the only copy of chain facts; one shared root holds G | accepted |
| [0014](0014-type-citation-and-foundation.md) | A content blob cites its type; the walk ends at a foundation | accepted |
| [0015](0015-lab-checkpoint-and-capability-objects.md) | Lab checkpoint, then capability objects, then the directories | accepted |
| [0016](0016-capabilities-gate-workspace-and-discovery.md) | Capabilities gate the menu, and a run is signed | accepted |
| [0017](0017-ipld-content-and-nested-readerships.md) | IPLD content, a prolly snapshot, and nested readerships | accepted |

Further open questions are listed in [03-architecture.md](../03-architecture.md).
