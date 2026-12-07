# ADR 0016: Capabilities gate the menu, and a run is signed

- Status: accepted
- Date: 2026-12-07
- Relates: [ADR 0011](0011-wendy-link-objects.md) (one content blob; data has no read or write tree), [ADR 0013](0013-chain-is-the-copy.md) (holder lists were a stand-in), [ADR 0008](0008-user-crypto-identity.md) (stage 5, enact signatures), [ADR 0015](0015-lab-checkpoint-and-capability-objects.md) (capability objects)

## Context

A principal was able to read a data payload when `read_holders` in `data_holders.json` said so. That file is not on the commit. It was a second access list beside the capability objects.

The menu a person sees should be the capabilities they possess. Those are reached by a walk from their discovery root. A locked workspace is the thing they run. Discovery and the menu are workspaces of that same kind.

A request that only names a principal does not show that the controlling user sent it. Starting a run is the act that must be signed. The paper holds the master seed so a deleted vault can be built again.

## Decision

1. **A principal-facing read of a data name returns a marker.** The payload is not in that response. OTP reads payloads while it runs a workspace the checker has allowed.
2. **The menu grants are `run-workspace`.** The resources are Menu, W1, W2, and Discovery. Menu and Discovery are locked workspaces. `any` covers every check and is not a menu entry. Helen’s four titles are written at genesis. Alice receives Menu, W2, and Discovery.
3. **Issuing a menu capability Wendy-links it from the holder’s discovery root and to a title leaf.** The holder is on that leaf’s read tree.
4. **`data_holders.json` is not written and is not consulted.** The checker’s copy of holder, verb, and resource is a volatile cache of the walked capability objects. The menu does not read that cache.
5. **Starting a run carries an ML-DSA-87 signature** over the principal, the workspace, and a nonce. The nonce stops a copied signature being sent again. Binding that nonce to a session is provisional and is to be revisited. The vault signs. Godot does not hold the seed. The paper is the user’s copy of the seed. Importing it rebuilds the vault. A run that has already started does not sign each later read.

## Consequences

- Direct `GET /v1/data_object` is a marker for every principal, including the holder of `any`.
- `run-workspace` on Discovery replaces a separate discovery verb on the menu.
- Lab paper strings `paper-helen-sk` and `mldsa87:paper-helen` are not key material. Issuance prints the sidecar seed and the real public key.
- `mix test` uses a test signer with the same interface. The lab path uses the sidecar.
