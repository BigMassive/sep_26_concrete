# Helen / Alice — CoT genesis and first workspaces

Status: **accepted storyboard** (2026-09-20). Not an ADR; it **promotes** paper items and **revises** how 0005/0008/0009 show up in Phase 2. Phase 1 vertical slice stays frozen. Coding brief: [12-helen-alice-build.md](12-helen-alice-build.md).

Do **not** reopen: lobbies as CoT membership, payments/vouchers, real RINA overlay, real seL4, 0008-5 signed HTTP, belief overlay, second OTP node, Phoenix, curl-as-user.

## Intent

One laptop (node-1). **Helen** (human name) is the first user; **King** is her **role** (bootstrap holder). She founds a Circle of Trust, then **Alice** is admitted, logs in, discovers names, and authors an information object with a Wendy-link.

Godot remains veneer; durable mutates are OTP HTTP → IPFS + IOTA Identity ([ADR 0004](decisions/0004-world-state-supervisor.md), [0007](decisions/0007-iota-did-head-authority.md)).

## Vocabulary locks

| Term | Meaning here |
|------|----------------|
| **King** | Bootstrap **role**, not a username. First holder is Helen. She holds the **any** capability ([ADR 0005](decisions/0005-bootstrap-capability.md)). |
| **G** | CoT **first-among-equals** **information** DID — the single root on **this** IOTA instance. Its object id is stored once in a shared `cot_root` object ([ADR 0013](decisions/0013-chain-is-the-copy.md)). Another CoT is another instance ([ADR 0010](decisions/0010-one-iota-instance-one-cot.md)). A later **node** of this CoT stays on this instance. |
| **D1** | Data: whitelist of **user** pubkeys (CoT membership of people). |
| **D2** | Data: whitelist of **node EK** pubkeys (boxes). |
| **D3** | Data: pubkey ↔ **username** (existing directory job, [ADR 0008](decisions/0008-user-crypto-identity.md)). |
| **D4** | Data: pubkey ↔ **PIN** (plaintext on IPFS for now; **tight read cap** — lab exception). |
| **D5** | Data: user pubkey ↔ DID of that user’s **discovery root**. |
| **EK** | Node endorsement key (hardware identity). Not the person’s ML-DSA key. |
| **Capability (authority)** | OTP record: holder pubkey, verb/resource, α/β/ω thresholds, optional pointer at a workspace CID. **Not** the GraphEdit picture. Access to a workspace or mutate is **cap-checked**; a layout “lock” is not the access control. |
| **any** | King’s special capability: **do anything anywhere** (bootstrap / do-anything, [ADR 0005](decisions/0005-bootstrap-capability.md)). Helen holds it in this beat — that is why she can run **W1**, not because W1 is unlocked. |
| **Workspace** | **Data** object: full GraphEdit layout (blocks, positions, wires, lock flags) so the scene can be rebuilt. **Title** is an **information** object Wendy-linked to that data. |
| **Vault** | Per-user, this-node process holding that user’s key material in **volatile** memory. Elixir `GenServer` (simple). Comment: **lab stand-in — rewrite as seL4 later.** No NIFs. |
| **Lab supervisor** | Harness god-view: `powered`, `boot_stage`, `zeroised`. Never holds bootstrap cap. |
| **Node supervisor** | BEAM dynamic supervisor of **tasks** on the working node (vaults, identity process, storage children). |
| **Use-vault** | Capability: only **that** principal may use **that** vault on this node. |
| **Wendy-link** | Bidirectional link between **any** information **or** data names (Mar_26 IINL pair). Each end is `{DID, commit CID}`. The CID is that name’s ContentHead commit at the moment the link is written, so the link keeps the version the user attached after the name moves on. Fail closed: write the IPFS commits, then move the IOTA ContentHeads; if either name cannot take the link, roll those heads back to the commits that were current. The error names the refused DID. A data link does not require that name's payload-write right. |

**Data vs information:** Both heads are a `ConcreteCommit` with the same content blob: bytes, and a `describes` citation that says how to interpret them. The foundation’s first commit is the one new blob with no citation ([ADR 0011](decisions/0011-wendy-link-objects.md)). Updating either one writes a new commit whose parent is the previous commit and moves the same DID’s ContentHead. A reader who may read the name may walk that parent chain and use an older content tree. The live head stays put. Putting older bytes back on the name is a new commit whose content tree is the old one.

Data has no read tree and no write tree. A principal-facing read returns a marker. Running a workspace is the capability. [ADR 0016](decisions/0016-capabilities-gate-workspace-and-discovery.md). That current right covers every ancestor. Information adds a non-empty read tree and write tree. An entry is a principal, a `list` DID (the live head of a data object whose bytes are a user list), or the marker `everyone` (every pubkey on this CoT’s D1, read live). The check passes if any entry matches. Helen’s **any** capability still covers a read or a write.

Labels are not fields on the object. Each former label is a leaf Wendy-link whose text is that string. `G` still contains `Circle of Trust`. The leaf contains `G`.

**Keys:** Product rule remains in-system **use-not-see**. **Labelled exception:** paper/bank (and genesis/import fields) may show human-readable keys. Godot must not keep seeds in `.tscn`.

## Physical node (mock)

Laptop: **on/off**, **zeroise**. Boot stages are lab-supervisor god-view. Zeroise clears this box. It does not delete the Circle of Trust on the chain. [ADR 0013](decisions/0013-chain-is-the-copy.md) says what happens next: on a configured instance the root object still holds G, so a new W0 on that chain fails. A blank circle is a new instance.

**Power off:** console dark **and** OTP refuses (or the node supervision subtree stops) so curl is not a live node.

**Session layers**

| Action | Effect |
|--------|--------|
| **Esc** | Stand up. **Session still that user** if they had logged in. |
| **Exit session** | Logout: drop **that user’s** vault **use** / αβω. Other users’ vaults untouched. Processes may remain but cannot **use Helen’s key** while Alice sits. |
| **Power off** | Volatile vaults die. Paper to re-import. |
| **Zeroise** | Local death of this box: vaults, session, capability list, and holder lists go, and a new endorsement key is minted. The console may offer King-making again. When Identity is configured, King-making still fails while the chain root holds a G. A blank Circle of Trust is a new instance (`session-up`). When Identity is not configured, the local flag is enough to reopen W0 ([ADR 0013](decisions/0013-chain-is-the-copy.md)). |

**CIK** at boot: not required this beat. **SRK-wrapped activity list** on disk: mention only, **do not build**.

Encrypted recovery of *tasks* later must never persist user private keys.

## Boot chooser

After power-on:

1. **Local:** has this box been set up? (any vault/principal on **this** node.)
2. **Network (later scene):** mock RINA — sign with **this EK**, is it on **D2**, resolve **G**. **This beat** is one node: implement **chooser copy + genesis**. Honest D2-reject needs a second EK/node later.

**EK on D2:** at **genesis**, node-1 **writes its own EK into D2** (“the node admits itself to itself”). A **later** box joining an **existing** CoT must **not** auto-write the remote G’s D2 — that remains wait / Helen updates D2.

**Genesis replay** after a successful G **fails**. Only **zeroise** returns the chooser to King-making.

## Capabilities and workspaces

OTP checks the **authority record**. Nothing is reachable because a workspace is “locked”; a principal may **run** or **mutate** only with a **covering capability**. GraphEdit is how a holder **runs** a workspace they can already access. Editing a graph in a way that would mint or widen authority must be **denied server-side**. Unlocking layout must **not** add verbs.

Most user caps in this beat **point at** a workspace CID. Helen’s King **any** capability (bootstrap / do-anything, [ADR 0005](decisions/0005-bootstrap-capability.md)) covers every verb/resource — including **W1**. Alice is denied W1 because she has **no covering cap**, not because W1 is a special locked object.

**α / β / ω:** each cap has thresholds. The **identity process** (username + PIN) is a King-started child on suitable nodes. **Stub:** success produces numbers that **pass** Alice’s bundle. This is **not** ML-DSA session binding ([ADR 0008](decisions/0008-user-crypto-identity.md) stage 5 later). OTP still trusts `principal_id` until then — **say so in UI/docs**.

**Identity process ≠ genesis.** Genesis is the system workspace below.

## Genesis exception (chicken and egg)

The **King-making GraphEdit** is **part of the underlying system** (boot chooser, uninitialized node). No prior cap. **Revisit** later. After success, 0005 applies: first principal + bootstrap mint is **one-shot**; **further** writes (G, D1–D5, workspaces) are **cap-checked as Helen**.

Node-up does not mint King. W0 is the one-shot mint. Replay fails unless zeroise. No two Kings.

## Workspaces in this beat

### W0 — King-making (system)

Entry: **username, public key, private key, 5-digit numeric PIN**. Sinks: D1–D5 (Helen’s root), **G** + Wendy-links from G to D1–D5, **this EK → D2**. **Vault** block: start Helen’s vault, load private material volatile. Then launcher.

### W1 — Introduce user

Cap-gated (Helen’s **any** covers it; a later dedicated “introduce-user” cap could too). Name, **public** key, **generated 5-digit PIN** (show once — paper exception). Wires **D1, D3, D4** (not D2). Creates **D5[Alice]** and Wendy-links Alice’s root to **G**. Grants Alice’s bundle: home, write-info, use-vault (her vault, once it exists), discovery. GraphEdit still **cannot widen authority** (Alice cannot rewire W1 because she has no covering cap, and save-layout cannot mint verbs).

### W2 — Write information + Wendy-links

Alice can run this because W1 granted her a **covering cap** pointing at W2 — not because the graph is “unlocked.” Text body. Read/write = a generic list of names (this beat still wires **D3**). Store-on = **this node** for now. Wendy-links are chosen on a force-directed graph: the information node about to be written is overlaid, and the user selects or deselects links. That picture is not access control. **Auto Wendy-link** the new object onto **the author’s D5 root**.

### Home / launcher

Post-login surface: list runnable workspaces, start processes, **discovery**, **Exit session**. “Home screen on any node” is a cap; this beat has one laptop.

**Exit to menu** leaves the open workspace or Discovery and returns here. Before genesis, the same control returns from the W0 graph to the empty-CoT **Overview**. It does not log out, drop vault use, or stand the body up. **Exit session** is still the logout. **Esc** still only unsits.

**Issuance tray** in the 3D room is **set dressing** this beat. Real path is workspaces (keys typed/imported). 0009 paper-pickup-as-keying is **superseded** for this story (do not leave two ways to become King).

## Discovery

Force-directed graph. For now, show the full mesh: data, information, and Wendy-link objects (those are information). An edge runs from the Wendy-link node to each end. Data and information use different colors. A link to the current head uses the current link color. A link to an older commit uses shades of one other color, darker as the parent-step count from the live head back to the pinned commit grows, through four steps. OTP sends that count as `version_distance`. Four or more steps, and a pin the walk does not reach, are both sent as 4. Godot does not walk the chain. An information node’s title is the first line of its text, trimmed and cut at 48 characters. A leaf’s text names the thing that leaf points at; the reader infers that along its edge. **Information:** only nodes this principal **may read**, including a Wendy-link object. **Data:** **markers** — existence, not bytes (especially D4). Naive OTP walk; start at **D5[user]** (and G if linked). Godot does not brute-force IPFS. A later view may replace this picture.

Temporary, for debugging: a Wendy-link that ends on early data (D1–D5, including each later D5, and workspace data) has `everyone` on its read tree and the creating principal on its write tree. Every D1 member can see that node. The data payload stays behind that data object’s own holders. A Wendy-link that ends only on information does not get this marker. Revisit when the view becomes programmable.

## First-person beat (single play)

**Scenario:** blank CoT, one node-1. Payments off.

### Scene 1 — Helen, genesis

**X:** Uninitialized OTP (no auto-King). Chooser offers King-making.  
**Y:** Power on, W0 GraphEdit.  
**Z:** Helen, keys, PIN; run graph.  
**Z′:** Helen vault; bootstrap; G; D1–D5; this EK on D2; launcher.  
**Fail:** replay genesis; Identity/IPFS fail ⇒ no half-CoT with a King and no G (retryable/atomic rule).

### Scene 2 — Alice’s paper (outside)

**X:** CoT exists; Alice ∉ D1.  
**Y:** Switch control to a **new Alice body** in the room (Helen remains at node-1 if seated). Identity desk sign: **Collect identities here**.  
**Z:** Alice receives human-readable keys (bank/paper) on the desk — full keys plus a **public-key copy**. She picks up the public slip and **hands it to Helen** (inventory give). PIN **not** yet — Helen will generate it.  
**Z′:** Alice cannot login. Alice does **not** see Helen’s seated console.

### Scene 3 — Helen adds Alice (W1)

**Z:** Switch back to Helen. **Populate** fills name + Alice **public** key from the handed slip (or the generated Alice persona) — **never Helen’s own keys**. Generated PIN; grants workspace caps.  
**Z′:** Alice on D1/D3/D4; D5[Alice] linked to G. Helen tells Alice the PIN.  
**Fail:** Alice has no covering cap for W1 (Helen’s **any** does); cannot write D2.

### Scene 4 — Helen Exit session

**Z′:** Helen’s vault **use** dropped. Seater free. Esc alone would have left Helen’s session live — she must **Exit**.

### Scene 5 — Alice login

**Y:** Identity process: username + PIN.  
**Z:** Success → **start Alice’s vault**, **import paper private key**. Stub αβω pass her caps. Home.  
**Fail:** wrong PIN; not on D1; no paper key ⇒ cannot sign/use (fail closed, not unsigned success).

### Scene 6 — Alice discovery

**Y:** Graph from D5[Alice] / G: info she may read, data markers.  
**Fail:** unread info omitted; D4 bytes not shown.

### Scene 7 — Alice authors

**Z:** W2: text; generic name list (D3 wired this beat) for read/write; Wendy-link picker; auto-link to her root.  
**Z′:** Discovery shows the new info node.  
**Fail:** no covering cap; GraphEdit cannot widen authority; picker cannot edit D3; either end cannot take the link ⇒ no half-link, and the refused DID is named.

## Named gaps (do not solve here)

- IOTA **ControllerCap** is still the **lab wallet**, not Helen ([ADR 0007](decisions/0007-iota-did-head-authority.md), [ADR 0013](decisions/0013-chain-is-the-copy.md)). Reading the cap id from the wallet does not move ownership.
- Signed HTTP / challenge (0008-5).
- Real seL4; NIF costume **rejected** — Elixir + comments only.
- Many vaults on many nodes.
- D4 PIN-on-IPFS residual (offline CID, 5 digits) — owner accepted with tight ACL.
- Honest D2 **reject** (second EK).
- Grants as CONCRETE objects, and folding data holder lists into them. The OTP capability list remains until that ADR.
- Payments, efficient search, second laptop.

## Implementation order (same story, several slices)

Code in this order; the play above is the demo once they exist:

1. Empty CoT / no auto-King; power refuse.  
2. Vault GenServer (Helen, then Alice); use-not-see; seL4 comments.  
3. G + D1–D5; EK→D2 at genesis; Wendy-links any DID; data = same DID new CID.  
4. Authority records ≠ graphs; W0/W1/W2 stored as data + title info.  
5. Identity process; stub αβω; Exit session.  
6. Launcher + discovery + W2 auto-link D5.

`mix test` must still pass. The host scenario `./scripts/godot-scenario.sh helen-alice` drives this console beat in one process. The joining playbook remains option C and is a separate path.

## Revises (when coding, expect ADR follow-ups)

- **0005:** mint at genesis workspace, not process start; replay fail; zeroise exception.  
- **0008:** D3 stays directory job; data may have CID + Wendy-link set; D4 PIN lab exception; vault Elixir not `CONCRETE_VAULT_DIR` as product.  
- **0009:** paper tray not the keying path this beat; spawn body still ≠ onboard.  
- **0004:** god-view allowlist includes power/boot/zeroise.  
- Wendy-link vocab: not info-only.
