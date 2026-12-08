# ADR 0017: IPLD content, a prolly snapshot, and nested readerships

- Status: **accepted**
- Date: 2026-12-08
- Revised: 2026-12-08. The lab stores an optional point, a prolly map of JSON nodes under the content link, a one-way background entry for a nested pair, and a per-name K_DAG whose IV is an HMAC of the plaintext. DAG-CBOR, Graphsync, and a range locator are still later. The default relate still writes both ends.
- Relates: [ADR 0011](0011-wendy-link-objects.md) (the running commit and the Wendy-link written on both ends), [ADR 0014](0014-type-citation-and-foundation.md) (`describes`, the foundation), [ADR 0016](0016-capabilities-gate-workspace-and-discovery.md) (the nonce on a signed run)

## Context

A commit is one JSON blob for its content. A Wendy-link end is `{DID, commit CID}` of the ContentHead at link time, and the same entry is stored on the link and on each end. That pin is the whole snapshot. A sentence inside it has no name of its own, so two wordings of one passage cannot share the unchanged parts, and a link cannot cite the sentence without citing the document.

The circle needs a content model that can name a part, a history that a citation can still pin, and a way to show a tighter wording to a smaller readership without telling the wider audience that the tighter wording exists. Several histories were compared. They do not agree on one object that should replace the commit.

[ADR 0011](0011-wendy-link-objects.md) remains the default: a link with no point, written on both ends. This record is the content shape the lab now stores, and the snapshot layout and the history of a collaborative type may still move later. The frame below is the part to keep while they move.

## Decision

### IPLD is the content approach

[IPLD](https://ipld.io/docs/data-model/) is the data model for the bytes. The values are maps, lists, strings, numbers, booleans, null, raw bytes, and links. A link is a CID. [DAG-CBOR](https://ipld.io/specs/codecs/dag-cbor/spec/) is the canonical codec, so the same value hashes the same way. An [IPLD schema](https://ipld.io/docs/schemas/) describes structure beside the bytes and matches by shape. A schema is not an ontology and does not say that the bytes are a `Person`.

`describes` stays that statement. The codec is the arrangement. The citation names the pattern: a sequence of `Byte`, a UTF-8 text, a map, a list of triples, and, when the bytes are a person, a set, or a capability, that data type. The foundation's first commit still has no citation. HQDM has sign, pattern, and `representation_by_pattern`, and no storage layout. IES separates a thing from its representation and does not specify a CID graph.

A `ConcreteCommit` is an IPLD map. Its slots are links: content, links, `parent_cid`, and for information the read tree and the write tree. Data and information use one content codec.

Three mechanisms sit on that model. They do not say what the bytes mean, and they do not merge two writers.

- A **selector** walks a DAG. The [spec](https://ipld.io/specs/selectors/) matches a node, a field, an index, a range, a recursive walk, or an ADL. Graphsync fetches the blocks the walk needs.
- An **ADL** is an optional lens. The stored form may be many blocks. The view is one map, one list, or one byte string. UnixFS is the file lens. A prolly tree is the lens for an ordered map of parts. A HAMT is a large unordered map.
- A **patch** is one edit of one document. [IPLD Patch](https://ipld.io/specs/patch/) is add, remove, replace, move, copy, and test, in order, all or nothing. It builds a new document and a new CID. Two patch lists are not required to commute. The parent chain stays the history.

### The snapshot is a prolly tree under the commit

The content link of a commit points at a prolly root, a content-addressed probabilistic B-tree, as in Noms and Dolt. Chunk boundaries come from the bytes, so the same part is the same CID whoever assembled the map. Entries are part id to bytes. Dolt lays those roots in an ordinary commit graph. That is the shape here. The commit remains the history object a ContentHead and a citation name. The part id is the hook a later line identity or a CRDT can use.

The grain is the chunk. One byte inside a chunk is a point, a `position` in that chunk's sequence of `Byte`. A node per byte is not the layout. `describes` on a root says the view is an ordered map of parts. Chunk boundaries, fanout, and the exact prolly parameters are not chosen. Another ordered map with content-defined chunks can replace this tree without reopening the commit or the citation.

### A Wendy-link end may name a point

An end keeps `{DID, commit CID}`. An optional **point** names one node inside that snapshot. An omitted point is the whole commit. A range, a set, and a subgraph are later locators. Until one of those exists, a passage is several point links, one per part, read together.

A point is a path to one node, a chunk CID, a part id, or the part id and the chunk together. One `position` may name one byte inside the chunk. A path is stable only because the commit is fixed. A chunk CID means those exact bytes wherever they reappear. A part id is the map key and survives edits of other parts. A bare offset into the live head is not a point.

`version_distance` still says that the pinned commit sits behind the live head. The link does not rewrite either end when the other changes. Catching up is a new Wendy-link.

A relationship that ties one sentence:

```text
wendy: did:iota:<chain>:w-sentence-17
ends:
  - did: did:iota:<chain>:report-tighter
    cid: <ContentHead commit of the tighter root at link time>
    point:
      part_id: sentence-17
      chunk: <chunk CID of the tighter wording>
  - did: did:iota:<chain>:report-looser
    cid: <ContentHead commit of the looser root at link time>
    point:
      part_id: sentence-17
      chunk: <chunk CID of the looser wording>
```

A second sentence is a second Wendy-link. Those two links are the passage.

### The link is its own secret, and readerships nest

One information commit has one read tree, so the two wordings are two objects. One root per readership. Anyone on a tighter read list is also on every looser read list. The looser root is the whole document. The tighter root stores only the parts that differ. Each tighter part has a Wendy-link to the looser part in the same slot. A tighter reader can open the looser root, and can assemble the tighter document by following the links. A further level links one step down.

The link is recorded on the tighter side only. Its read list is the tighter readership. Its key is the tighter object's key. The looser root, the looser part, and discovery do not name the tighter CID. A named CID leaks existence even when the bytes are ciphertext. Creating the tie needs write on the tighter root and read of the looser part. It does not write a background entry on the looser object.

[ADR 0011](0011-wendy-link-objects.md) still writes the entry on every end when the caller does not ask for one side, and a link that touches early data still puts `everyone` on its read tree. A nested pair asks for the tighter side only. A range locator, when it comes, would still sit inside one object's read list. It would not be an access boundary.

### One key per named object

**K_DAG** is one symmetric key for the IPFS DAG of one named object. Encrypting that DAG does not change the history model. A holder of the key can read the head and every ancestor, which matches current access covering the parent chain. A cryptographic history cut-off would be a different key, and so a different object. Shared paragraphs and a sensitive sentence do not share a key. Structural sharing stops at the key boundary.

A CID of ciphertext pins those bytes. Fetching does not need the key. Reading does. The same plain bytes share a CID only when the encryption is deterministic for that key. That choice is open. A path is applied after decryption. A chunk CID may be the ciphertext. A part id lives in the decrypted map. Selectors, patch, and ADLs see only links left in the clear, or blocks the key can open. A capability is how the key is given. A signature on the ciphertext and a signature on the plaintext are different checks. `describes` stays outside the ciphertext unless the type itself is secret.

### What is the standard, and what may change

The frame to keep:

- An IPLD commit of one codec, with `describes` on every blob except the foundation's first.
- A citation pins a commit CID and does not follow the live head. A DID has one ContentHead.
- A Wendy-link end is that citation plus an optional point. An omitted point means the whole commit. A passage is several such links.
- Starting a change is a signature over the principal, the act, and a nonce. Binding that nonce to a session stays the revisit in [ADR 0016](0016-capabilities-gate-workspace-and-discovery.md).
- A type is single-writer or collaborative, and a collaborative type names its merge. There is no universal merge. Until a type names one, the parent chain is the history.

What may be replaced without a new theory of names:

- The prolly tree, by another content-addressed ordered map.
- The parent chain of a collaborative type, by a proved merge for that type: commuting operations, a join-semilattice, or a line graph.
- A locator that is a range, a set, or a subgraph. Several point links stand in for it until then.
- The link's key, if a later case must hide the pairing from someone who can already read the sensitive wording.
- Whether encryption inside one key is deterministic.
- Audiences that do not nest. They need their own decision.

### What was considered

The parent chain stays the citation target. Independent edits do not combine. Jujutsu's stable change id is a cousin of the part id, not a replacement for the commit CID.

Pijul records the change, not the snapshot after it. A change commutes or it depends. A line's identity is the change that introduced it. Conflicts stay in the graph. Only lines, files, and renames fit. An IPLD patch stored inside a change does not become commutative. Darcs tried to prove commutation for arbitrary patches. Conflictor patches were incomplete and some merges were exponential. xit sends snapshots and builds patches locally. patchflow hashes the value the author saw so a later merge does not change that patch.

Shapiro's CRDTs prove a type, not every collaborative act. Op-based updates commute under causal delivery. State-based merges are a least upper bound. The proof is of the abstract type. Radicle and Merkle-CRDTs union a graph of signed commits and replay it. A citation of one CID stays a snapshot pin. Automerge is a JSON change graph. Hypercore and Secure Scuttlebutt are one signed log per key. Matrix resolves a room DAG to one state by power, time, and event id. One update wins, and a state reset can drop a fact that is still in the graph. ActivityPub and XMPP federate servers and have no convergence theorem. Briar and the AT Protocol keep one log or one signed tree per person. Operational transformation rewrites concurrent edits, usually at a server. W3C PROV names an entity, an activity, an agent, and a derivation, and does not store or merge them.

One JSON blob plus a path cannot give one span its own key. A hand-built tree of parts shares nodes only when the chunking does not depend on insertion order. UnixFS and a HAMT stay available as other lenses. One object with two read lists cannot, because one commit has one read tree. One root with the sensitive value under a second key tells every reader of the root that the value exists. A Wendy-link the wide audience can read, or a background entry on the looser end, tells them a tighter wording exists.

## Consequences

- A Wendy-link end may carry a point: `part_id`, `chunk`, `path`, and a `position` only together with a chunk. An omitted point is the whole commit. `relate` still writes the background entry on both ends unless `background: :left` or `:right`.
- `Readership.overlay` builds the two prolly roots, seals each under its own key, and links each tighter part one way. A passage is those links. The looser read list includes the tighter readers.
- The lab codec is still JSON. The maps are the IPLD model. DAG-CBOR is the codec still to swap in. `Selector` walks one path. `IpldPatch` applies one ordered patch and does not write the commit. Neither is Graphsync.
- The prolly boundary and the leaf size of four are lab parameters. The HMAC-derived IV is the lab stand-in for deterministic encryption inside one key. Both may change.
- A range, a set, or a subgraph locator stays paper. Helen–Alice and the block mint are unchanged.
- [ADR 0011](0011-wendy-link-objects.md) still describes a link with no point and a background entry on every end. That remains the default.
