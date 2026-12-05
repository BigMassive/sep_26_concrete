# ADR 0013: The chain is the copy of chain facts

- Status: accepted
- Date: 2026-12-05
- Relates: [ADR 0007](0007-iota-did-head-authority.md) (ContentHead is the head; OTP is the executor), [ADR 0010](0010-one-iota-instance-one-cot.md) (one instance, one Circle of Trust; decision 4 required a single root and left the refusal unbuilt), [ADR 0011](0011-wendy-link-objects.md) (one commit shape; data holder lists stay off the commit), [ADR 0005](0005-bootstrap-capability.md) (the bootstrap capability stays an OTP record until a later ADR)

## Context

A new reader meets two stores and is entitled to ask which one is telling the truth.

IOTA Identity, on this lab's localnet, holds a DID document for each name. The document's ContentHead is an `ipfs://` CID. IPFS holds the commit that CID names: content, links, and, for information, the read tree and the write tree. That pair is the Circle of Trust's memory. It is what another node could read if it dialed the same instance.

OTP, the Elixir node, was the first place those facts were written down, and a lot of them are still written down again beside the chain. `bootstrap.json` remembers `g_did` and the D1–D5 map. `info_objects.json` remembers trees the commit already holds. `data_objects.json` remembers payloads, CIDs, and links as well as the holder lists. `workspaces.json` remembers layouts that are the payload of a data object. `user_directory.json` remembers `{public_key, username}` pairs that D3 already is. `iota_heads.json` remembers ControllerCap ids the lab wallet already owns as chain objects. When those files and the chain disagree, a reader cannot tell which one a restart will believe.

ADR 0010 already said G is the single root and that a later attempt to create another root on the same instance fails. Its consequences paragraph then said the opposite of the enforcement: `g_did` stays a cache, and the ADR does not add the refusal. Nothing on the chain distinguished "this Identity object is G" from "this Identity object is Alice's note." G was G because the JSON map said so. Zeroise cleared the map, minted a new endorsement key, and allowed W0 again, which created a second G on the same localnet. The button doc 11 calls the only legal way back to King-making was also the way to break the single-root rule.

Some OTP state is not a copy of the chain, and retiring it would delete the node. The vault holds volatile private keys and is the stand-in for a later seL4 process on this box. Power, boot stage, this box's endorsement key, who is logged in, and whose vault is in use are the state of the machine, not of the Circle of Trust. The capability list (Helen's **any** capability, and the records W1 appends so Alice may run W2) is a real check, and it is not yet a CONCRETE object. Data `read_holders` and `write_holders` are the access rule ADR 0011 deliberately left off the commit. Those stay for a following activity.

The lab wallet is a harness key. It owns the ControllerCaps that sign `propose_update`. OTP checks a capability before it asks the wallet to move a head. The chain does not see that check. Describing Helen as the on-chain controller of her names would be false. Moving each ControllerCap into that user's vault is a later custody step. It is not the same work as storing the grants users give each other.

## Decision

1. **G is a field in one shared chain object**, published with a small first-party package `cot_root` beside the Identity package. The object starts empty. The first successful genesis fills it with G's Identity object id. A second fill fails. The harness records the package id and the shared object's id the way it records the Identity package id. Those ids are how this node finds the singleton. They are not a copy of G. OTP does not keep a `g_did` that can disagree with the object.
2. **A member finds the Circle of Trust by reading that object**, then walking Wendy-links from G. D1–D5 and the workspace titles are reached by that walk. Workspace titles are linked from G at genesis so the launcher has a chain path. Heads, payloads, link trees, and information read and write trees are read from ContentHead and IPFS. The JSON files that repeat them are not authority and are not written when Identity is configured: `info_objects.json`, the payload and link half of the data index, `user_directory.json`, `workspaces.json`, and `iota_heads.json`. ControllerCap ids are read from objects the lab wallet owns.
3. **A genesis that dies mid-way may leave orphan Identity objects.** The root object is filled only when G and D1–D5 have taken their heads. Orphan IPFS blobs were already acceptable. Orphan names are the same kind of leftover. They are not a second root, because the root object did not move.
4. **Zeroise is the local death of this box.** It clears vaults, the session, the capability list, holder lists, and this box's endorsement key, and the console returns to the chooser. On a node whose Identity package is configured, the next genesis on that same chain fails while the root object is filled. A blank Circle of Trust is a new IOTA instance (`session-down` then `session-up`). The unconfigured lab-DID path has no chain root, so zeroise there may still reopen King-making by the local flag. That path remains for tests and for a node that was started without a published package. New work uses the configured path.
5. **OTP keeps the node.** The vault, power, boot stage, this box's endorsement key, the live session, and the executor (capability check, IPFS write, PTB, HTTP for Godot) stay. Godot still talks only to OTP.
6. **Two authority facts stay on the node until a following ADR.** The capability list in the bootstrap record, and `read_holders` / `write_holders` for data names. The following activity makes a grant from one user to another a CONCRETE object under the same name → head rules, and folds those holder lists into that model. Helen's **any** capability is the root grant. What W1 gives Alice is the first ordinary grant. ADR 0005 and ADR 0007 still place the bootstrap capability off the ledger until that record exists. This ADR does not move it.
7. **The lab wallet is a harness key.** OTP is the policy check. Reading ControllerCap ids from the wallet does not make the wallet a capability in the ADR 0005 sense. Transferring a ControllerCap into a user's vault, and signing HTTP with ML-DSA (ADR 0008 stage 5), are later. They stay different keys from the grants in decision 6.
8. **The typed BEAM Identity client waits.** This slice still shells out to `iota client ptb`. The root object's transaction is part of that harness. A typed client is due after that shape has stopped moving. The Python ML-DSA sidecar stays. It is the external issuer, not a directory.

## Consequences

- ADR 0010 decision 4 is what this record implements. ADR 0010's decision text is unchanged. Its consequences paragraph that left the refusal unbuilt is superseded by decision 1 here.
- Restart of a configured node rebuilds its view by reading the root object and walking IPFS. A stale JSON index must not win.
- D3 is the user directory. The older `ConcreteUserDirectory` blob is withdrawn where Identity is configured.
- The host scenario through Alice login remains the veneer check for this slice. Discovery and W2 in that scenario arrive with the grant objects, because that is when the assertion stops depending on the OTP capability list.
- `./scripts/godot-playbook.sh` remains the known red peer.
- History cut-off capabilities, a second OTP node, RINA, funding, and the belief overlay stay paper. The grant activity is what would let a second node see authority. It does not add the second node.
- Plaintext D4, and the temporary `everyone` read marker on Wendy-links that touch early data, are unchanged lab exceptions. The grant activity is what revisits `everyone`.
