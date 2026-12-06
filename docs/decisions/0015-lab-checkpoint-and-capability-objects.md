# ADR 0015: A lab checkpoint, then capability objects, then the directories

- Status: accepted
- Date: 2026-12-06
- Relates: [ADR 0009](0009-godot-scenario-worlds.md) (a full snapshot is harness), [ADR 0013](0013-chain-is-the-copy.md) (the chain is the copy; the capability list stayed on the node), [ADR 0014](0014-type-citation-and-foundation.md) (a citation exists; the consequences listed the data-type block before the authority objects)

## Context

A blank circle starts with `session-up`. That deletes `lab/data/`, starts a new IOTA localnet, and publishes a new Identity package. The full HQDM mint does not finish inside the host scenario's 900s limit, so Helen–Alice stays on the block mint. Continuing a circle that already holds the foundation and HQDM means putting that lab aside and bringing the same chain back, without a new publish.

The authority record in this prototype is a **capability**. Grant is the act: a boss grants a capability to a user. IES `GrantOfAuthority` remains the pattern name when that pattern is cited. IES uses Capability for a disposition, such as what a vehicle can do, and this record does not use that class for authority.

ADR 0014's consequences listed the data-type block and the D1–D5 reshape before the authority objects. The owner set a different order. The check should read capability objects while D1–D5 are still the tables the console already uses. The directory reshape follows, once those objects are what the check reads. A restart finds the foundation, HQDM, and each capability only when G is related to them.

## Decision

1. **A named lab checkpoint is harness.** `session-save` stops the lab and copies `lab/data/` to `lab/saves/<name>/`. `session-load` replaces `lab/data/` from that copy, starts IPFS and IOTA, and starts OTP. It does not publish a new Identity package or a new root object. A blank circle is still `session-up`. Checkpoints are not committed. They are not a second ledger, and they are not the Godot outer lobby.
2. **The authority object is a capability.** Helen's **any**, and each narrower record W1 writes, are data objects. Once those objects exist, the check reads them. While genesis is still minting, before the objects exist, the bootstrap holder still authorises that mint. Vault, session, and power stay the state of this box. `describes` is written when the data-type block names the capability.
3. **G is related to the foundation, the HQDM graph, and each capability**, the same way G is related to D1. A rebuild that walks from G finds them.
4. **The directory reshape is the activity after the check reads capabilities.** That activity mints the data-type block and reshapes D1–D5 into individuals. Helen–Alice stays on the block mint.
5. **This record sets the build order.** ADR 0014's citation and foundation stand. The order in that record's consequences is replaced by: lab checkpoint, capability objects, then the data-type block and the D1–D5 reshape together.

## Consequences

- `session-down` still wipes. A save stops the lab and keeps `lab/data/` long enough to copy it.
- `mix test` stays on fakes. A live checkpoint test is a harness run, not a second circle inside the suite.
- A checkpoint is tied to the code that saved it. Loading one from before capability objects exist does not invent those objects.
- The outer lobby and persona placement in ADR 0009 stay unbuilt. This checkpoint is the chain and the node, not the room.
