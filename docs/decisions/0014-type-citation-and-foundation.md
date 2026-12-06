# ADR 0014: A content blob cites its type, and the walk ends at a foundation

- Status: accepted
- Date: 2026-12-06
- Relates: [ADR 0011](0011-wendy-link-objects.md) (one commit shape), [ADR 0013](0013-chain-is-the-copy.md) (chain is the copy; grants stay a following activity), [ADR 0005](0005-bootstrap-capability.md) (bootstrap capability stays an OTP record until a grant object exists), [07](../07-programme-map.md) (ontologies, starting from HQDM)

## Context

A data commit and an information commit share one content blob of bytes ([ADR 0011](0011-wendy-link-objects.md)). Text is one way to interpret those bytes. Nothing in the bytes themselves says which description was current when they were written.

The circle now mints HQDM at genesis. Types for a person, a display name, a public key, a PIN, a node, a membership, and a discovery root are a further block that cites HQDM. A grant, when that activity is built, needs the same kind of pointer. If each of those objects pointed at a type by DID alone, a later edit of the type would change what an old commit claimed to be.

The word for `{DID, commit CID}` in this record is **citation**. Pin remains the IPFS word for keeping a block. A Wendy-link end is the same pair. This ADR names that end a citation. The one content blob is ADR 0011.

The walk has to stop. A type commit can cite another type. `DisplayName` cites sequence and `Byte`. Something the node can read without a DID has to sit under `Byte`.

## Decision

1. **A content blob carries one `describes` citation.** The value is `{DID, commit CID}`. It names how to interpret those bytes at the commit current when they were written. A later edit of the type does not retarget an old blob. The field sits on the blob beside the bytes, so a reader can find the interpretation before treating the bytes as a particular encoding. The foundation’s first commit is the exception, and decision 2 says why. A commit written before the field existed stays readable. Omitting the citation on any other new blob leaves the bytes meaningful only to code that already expects their shape.
2. **The walk ends at one shipped foundation.** The node binary already opens a commit, reads the blob, and parses the small triple encoding. `rdf:` and `rdfs:` stay IRIs and are not minted per circle. The foundation is the first object genesis mints. The program recognizes it by the shipped bytes and by a leaf from G. Its first commit has no citation. A later commit may cite itself. A reader who reaches that DID stops.
3. **The foundation is small.** `Byte` and its 256 members. Sequence and position, so a sign can be bytes in an order. `DataType`, a class of class. The meaning of a citation. The foundation DID is minted first, with those triples that stand on their own. HQDM is minted next, from its own file. A later commit of the foundation then cites the minted HQDM `class_of_class`. The vendored HQDM file is not edited. Recognition of the foundation does not depend on that later citation.
4. **Further types are a later block.** `Person`, `DisplayName`, `PublicKey`, `Pin`, `EndorsementKey`, `Node`, `Membership`, and `DiscoveryRoot` are members of `DataType`. Sign types cite HQDM `pattern`. Relationship types cite `kind_of_relationship_with_signature`. An encoding, such as a JSON payload or a triple list, is a pattern of how signs are arranged in a commit. It is not itself a member of `DataType`. `Pin` here is the console secret.
5. **D1–D5 become sets of individuals.** Membership, node, resolvable name, credential, and discovery root. The public key lives once, on the person, as a sign of type `PublicKey`. Display names are their own signs. Several names can cite one person. This ADR records that shape. The running genesis payloads stay the tables they are until a following activity. Helen–Alice does not change with this record.
6. **Grants come after the citation exists.** A grant object carries a `describes` citation. ADR 0005 and ADR 0013 stay in force until that activity: the capability list remains on the node. Vault, session, and power stay the state of this box. A ciphertext is a sign of type `Ciphertext`. The plaintext type is a separate statement.

## Consequences

- The build order after this record is: ship and mint the foundation before HQDM; put `describes` on new blobs other than the foundation’s first commit; mint the data-type block and reshape D1–D5; then grant objects. Each of those is its own activity. This ADR does none of them.
- A commit written before `describes` existed stays readable. The foundation’s first commit is the one new blob that carries no citation.
- A citation and an IPFS pin are different acts. Citing a type does not tell IPFS to keep a block.
- The checker is still not frozen to one ontology file. A later citation may name a newer HQDM, or the published IES top and core. An existing citation keeps the commit it named.
- [ADR 0015](0015-lab-checkpoint-and-capability-objects.md) replaces the build order in these consequences. The citation and the foundation stand. The order is a lab checkpoint, then capability objects, then the data-type block and the D1–D5 reshape together.
