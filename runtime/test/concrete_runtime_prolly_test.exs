defmodule ConcreteRuntime.ProllyTest do
  use ExUnit.Case, async: false

  alias ConcreteRuntime.TestKit

  setup do
    TestKit.put_fakes()
    {:ok, _} = start_supervised(TestKit.Store)
    TestKit.Store.reset()
    on_exit(fn -> TestKit.clear_fakes() end)
    :ok
  end

  test "an omitted point is the whole commit, and a point round-trips" do
    ipfs = TestKit.FakeIPFS

    whole =
      %{wendy: "did:concrete:lab:w", ends: [%{did: "did:concrete:lab:a", cid: "bafyhead"}]}

    {:ok, cid} =
      ConcreteRuntime.Commit.write(ipfs,
        content: ConcreteRuntime.Commit.info_content("note"),
        links: [whole],
        read: [%{kind: :principal, id: "mldsa87:helen-test-pk"}],
        write: [%{kind: :principal, id: "mldsa87:helen-test-pk"}]
      )

    {:ok, loaded} = ConcreteRuntime.Commit.load(ipfs, cid)
    [entry] = loaded.links
    assert entry.ends == [%{did: "did:concrete:lab:a", cid: "bafyhead"}]
    refute Map.has_key?(hd(entry.ends), :point)

    pointed = %{
      wendy: "did:concrete:lab:w2",
      ends: [
        %{
          did: "did:concrete:lab:tighter",
          cid: "bafyt",
          point: %{part_id: "sentence-17", chunk: "bafychunk", position: 3}
        },
        %{
          did: "did:concrete:lab:looser",
          cid: "bafyl",
          point: %{part_id: "sentence-17", chunk: "bafychunk2", path: "/parts/sentence-17"}
        }
      ]
    }

    {:ok, cid2} =
      ConcreteRuntime.Commit.write(ipfs,
        content: ConcreteRuntime.Commit.info_content(""),
        links: [pointed],
        read: [%{kind: :principal, id: "mldsa87:helen-test-pk"}],
        write: [%{kind: :principal, id: "mldsa87:helen-test-pk"}]
      )

    {:ok, again} = ConcreteRuntime.Commit.load(ipfs, cid2)
    [got] = again.links

    assert hd(got.ends).point == %{part_id: "sentence-17", chunk: "bafychunk", position: 3}
    assert List.last(got.ends).point.part_id == "sentence-17"
    assert List.last(got.ends).point.path == "/parts/sentence-17"

    bare = ConcreteRuntime.Commit.dump_ending(%{did: "d", cid: "c", point: %{position: 2}})
    refute Map.has_key?(bare, "point")
  end

  test "the same parts share a root, and an unchanged part keeps its chunk" do
    ipfs = TestKit.FakeIPFS

    parts = %{
      "s1" => "alpha",
      "s2" => "beta",
      "s3" => "gamma",
      "s4" => "delta",
      "s5" => "epsilon"
    }

    assert {:ok, first} = ConcreteRuntime.Prolly.store(ipfs, parts)
    assert {:ok, second} = ConcreteRuntime.Prolly.store(ipfs, parts)
    assert first.root == second.root
    assert first.chunks == second.chunks

    changed = Map.put(parts, "s5", "epsilon-edited")
    assert {:ok, edited} = ConcreteRuntime.Prolly.store(ipfs, changed)
    refute edited.root == first.root
    assert edited.chunks["s1"] == first.chunks["s1"]
    refute edited.chunks["s5"] == first.chunks["s5"]

    assert {:ok, read} = ConcreteRuntime.Prolly.read(ipfs, first.root)
    assert read == parts
  end

  test "one key shares ciphertext, and a second key does not open it" do
    ipfs = TestKit.FakeIPFS
    key = ConcreteRuntime.KDag.key_for("report-looser")
    other = ConcreteRuntime.KDag.key_for("report-tighter")
    parts = %{"sentence-17" => "bland wording"}

    assert {:ok, sealed} = ConcreteRuntime.Prolly.store(ipfs, parts, key: key)
    assert {:ok, again} = ConcreteRuntime.Prolly.store(ipfs, parts, key: key)
    assert sealed.chunks["sentence-17"] == again.chunks["sentence-17"]

    assert {:ok, other_tree} = ConcreteRuntime.Prolly.store(ipfs, parts, key: other)
    refute other_tree.chunks["sentence-17"] == sealed.chunks["sentence-17"]

    assert {:ok, %{"sentence-17" => "bland wording"}} =
             ConcreteRuntime.Prolly.read(ipfs, sealed.root, key)

    assert {:error, :kdag} = ConcreteRuntime.Prolly.read(ipfs, sealed.root, other)
    assert {:error, :kdag_required} = ConcreteRuntime.Prolly.read(ipfs, sealed.root)
  end

  test "a selector names one node, and a failed patch leaves the document" do
    doc = %{"parts" => %{"sentence-17" => "bland"}, "n" => 1}

    assert {:ok, "bland"} = ConcreteRuntime.Selector.resolve(doc, "/parts/sentence-17")

    assert {:ok, %{"parts" => %{"sentence-17" => "tight"}, "n" => 1}} =
             ConcreteRuntime.IpldPatch.apply(doc, [
               %{"op" => "test", "path" => "/n", "value" => 1},
               %{"op" => "replace", "path" => "/parts/sentence-17", "value" => "tight"}
             ])

    assert {:error, :patch_test} =
             ConcreteRuntime.IpldPatch.apply(doc, [
               %{"op" => "test", "path" => "/n", "value" => 9},
               %{"op" => "replace", "path" => "/parts/sentence-17", "value" => "should-not-land"}
             ])

    assert {:ok, "bland"} = ConcreteRuntime.Selector.resolve(doc, "/parts/sentence-17")

    assert {:ok, moved} =
             ConcreteRuntime.IpldPatch.apply(doc, [
               %{"op" => "copy", "from" => "/parts/sentence-17", "path" => "/kept"},
               %{"op" => "remove", "path" => "/n"}
             ])

    assert moved["kept"] == "bland"
    refute Map.has_key?(moved, "n")
  end
end
