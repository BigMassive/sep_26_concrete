# ADR 0012: The issuance document is inventory

- Status: accepted
- Date: 2026-12-05
- Supersedes in part: [ADR 0009](0009-godot-scenario-worlds.md) decision points 10 and 11 (collecting the paper binds a principal and is how King comes to exist). The rest of ADR 0009 stands.
- Relates: [11](../11-helen-alice-cot-beats.md) (W0 and login are the keying path), [12](../12-helen-alice-build.md), [ADR 0008](0008-user-crypto-identity.md) (the person is the index-0 public key; the vault holds the private material)

## Context

ADR 0009 is the decision that people act in a Godot room and that the laptop is a prop whose console talks to OTP. Most of it is still the law: the listen-server is there from the start, Esc stands the body up, spawning a body is not onboarding, and belief overlay waits.

Two paragraphs of that ADR describe an earlier chronology. They say an avatar who has not collected an in-world issuance document must not mutate, and that collecting the document binds the body to an index-0 ML-DSA-87 public key by calling the sidecar onboard. Under that story the first paper in a blank world is how King comes to exist.

The Helen / Alice storyboard replaced that chronology, and the code followed the storyboard. The tray and the sign "Collect identities here" are set dressing. Picking up the paper moves inventory. It does not call onboard, does not mint the bootstrap capability, and does not set the session principal. W0, the King-making workspace, is the one-shot mint: username, public key, private key, and a five-digit PIN, typed or populated on the console. A later person binds at login, when their paper private key is imported into their own vault. `p.keyed` means a real session.

The hazard of leaving the old paragraphs as the latest word is a second King-making path. A reader of ADR 0009 alone will wire pickup back to onboard. This record is the reversal, so the decision file says so. ADR 0009's decision text stays where it is. Its status line names this record.

## Decision

1. The issuance document is an inventory prop. Pickup, give, and the public-key slip are the story of issuance that happened outside the node.
2. A body becomes a principal in W0 (the first user, once) or at login with the paper private key (a later user). Sidecar onboard from a 3D overlap is withdrawn.
3. Godot still must not store seeds in scene files. The product vault is not the 3D prop. The lab exception that paper and the genesis fields may show key material stands ([11](../11-helen-alice-cot-beats.md)).
4. The rest of ADR 0009 stands, including option C as the eventual honest peer and the tray remaining in the room.

## Consequences

- There is one way to become King on a fresh node: W0. Replay fails unless this box has been zeroised and, when Identity is configured, the chain has no root yet ([ADR 0013](0013-chain-is-the-copy.md)).
- The host scenario `helen-alice` still drives pickup as inventory. Extending that scenario through discovery and W2 waits for the capability activity named in ADR 0013. `./scripts/godot-playbook.sh` stays the known red peer.
