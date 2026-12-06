# Lab checkpoint, capabilities, and the directories

Working plan for [ADR 0015](decisions/0015-lab-checkpoint-and-capability-objects.md). Three stages, in this order. Each stage is committed on its own. Helen–Alice stays on `HQDM_MINT=block`.

1. Named lab checkpoint — in the lab.
2. Capability objects — next.
3. Data-type block and D1–D5 — after the check reads capabilities.

## 1. Named lab checkpoint

`./scripts/session-save.sh <name>` stops Godot, OTP, and the containers, and copies `lab/data/` to `lab/saves/<name>/`. `./scripts/session-load.sh <name>` replaces `lab/data/` from that copy, starts IPFS and IOTA, and starts OTP. It does not publish a new Identity package or a new `cot_root`. A blank circle is still `./scripts/session-up.sh`, and `./scripts/session-down.sh` still wipes.

The copy includes the IPFS repo, the IOTA localnet, the Identity package id, the root object id, the node directory, and the vaults. The mint mode is stored beside the copy so a loaded node does not advertise a full mint it did not run. Checkpoints are gitignored. They are harness, not a second ledger.

## 2. Capability objects

Helen's **any**, and each narrower record W1 writes, become data objects. The payload names the holder, the verb, and the resource. The meaning is a set of citations into the foundation and HQDM commits already minted. Once those objects exist, the check reads them. During genesis, before they exist, the bootstrap holder still authorises the mint. Vault, session, and power stay on the node.

G is related to the foundation, to the HQDM graph, and to each capability, the same way it is related to D1. D1–D5 stay the tables they are. `describes` waits for the data-type block.

## 3. Data-type block and D1–D5

Mint `Person`, `DisplayName`, `PublicKey`, `Pin`, `EndorsementKey`, `Node`, `Membership`, and `DiscoveryRoot` as one block, after the foundation and HQDM. Reshape D1–D5 into sets of individuals. The public key lives once, on the person. Display names are their own signs. D5 cites that person. Capability objects gain `describes` in the same activity. The block mint stays one object, so Helen–Alice does not take the per-name HQDM path.
