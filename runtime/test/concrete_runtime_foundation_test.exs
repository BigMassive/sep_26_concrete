defmodule ConcreteRuntime.FoundationTest do
  use ExUnit.Case, async: false

  alias ConcreteRuntime.TestKit

  test "parses the shipped foundation" do
    assert {:ok, doc} = ConcreteRuntime.Foundation.parse_file()
    assert doc.prefixes["foundation"] == "urn:concrete:foundation#"
    assert doc.prefixes["rdf"] == "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    assert doc.prefixes["rdfs"] == "http://www.w3.org/2000/01/rdf-schema#"
    refute Map.has_key?(doc.prefixes, "hqdm")

    bytes =
      doc.triples
      |> Enum.filter(&(&1.p == "rdf:type" and &1.o == "foundation:Byte"))
      |> Enum.map(& &1.s)
      |> Enum.sort()

    expected =
      Enum.map(0..255, fn n ->
        hex = n |> Integer.to_string(16) |> String.pad_leading(2, "0") |> String.downcase()
        "foundation:" <> hex
      end)

    assert bytes == expected

    subjects = MapSet.new(doc.triples, & &1.s)

    for name <- [
          "foundation:Byte",
          "foundation:sequence",
          "foundation:position",
          "foundation:DataType",
          "foundation:Citation"
        ] do
      assert name in subjects
    end

    assert Enum.any?(doc.triples, &(&1.s == "foundation:position" and &1.p == "rdfs:domain"))
    assert Enum.any?(doc.triples, &(&1.s == "foundation:position" and &1.o == "foundation:Byte"))
    assert Enum.any?(doc.triples, &(&1.s == "foundation:did" and &1.o == "foundation:Citation"))
    assert Enum.any?(doc.triples, &(&1.s == "foundation:cid" and &1.o == "foundation:Citation"))

    refute Enum.any?(doc.triples, fn %{s: s, p: p, o: o} ->
             String.starts_with?(s, "hqdm:") or String.starts_with?(p, "hqdm:") or
               String.starts_with?(o, "hqdm:")
           end)
  end

  describe "describes" do
    setup do
      TestKit.put_fakes()
      {:ok, _} = start_supervised(TestKit.Store)
      TestKit.Store.reset()
      on_exit(fn -> TestKit.clear_fakes() end)
      :ok
    end

    test "an old blob with no citation still loads" do
      ipfs = TestKit.FakeIPFS
      blob = %{"type" => "ConcreteContentBlob", "kind" => "data", "payload" => %{"n" => 1}}
      {:ok, blob_cid} = ipfs.add_json(blob)
      {:ok, tree} = ipfs.add_json(%{"type" => "ConcreteGitTree", "branches" => [blob_cid]})
      {:ok, links_blob} = ipfs.add_json(%{"type" => "ConcreteLinksBlob", "entries" => []})

      {:ok, links_tree} =
        ipfs.add_json(%{"type" => "ConcreteGitTree", "branches" => [links_blob]})

      {:ok, commit} =
        ipfs.add_json(%{
          "type" => "ConcreteCommit",
          "content_tree" => tree,
          "links_tree" => links_tree,
          "parent_cid" => nil
        })

      assert {:ok, loaded} = ConcreteRuntime.Commit.load(ipfs, commit)
      assert loaded.content["payload"] == %{"n" => 1}
      assert ConcreteRuntime.Commit.describes(loaded.content) == nil
    end

    test "a new commit may carry the citation beside kind" do
      ipfs = TestKit.FakeIPFS
      citation = %{"did" => "did:iota:test:0x1", "cid" => "bafyold"}

      content =
        ConcreteRuntime.Commit.data_content(%{"k" => "v"}, describes: citation)

      assert content["kind"] == "data"
      assert content["describes"] == citation
      refute Map.has_key?(content["payload"], "describes")

      info =
        ConcreteRuntime.Commit.info_content("title", describes: citation)

      assert info["text"] == "title"
      assert info["describes"] == citation
      refute Map.has_key?(info, "payload")

      assert {:ok, cid} = ConcreteRuntime.Commit.write(ipfs, content: content, links: [])
      assert {:ok, loaded} = ConcreteRuntime.Commit.load(ipfs, cid)
      assert ConcreteRuntime.Commit.describes(loaded.content) == citation

      plain = ConcreteRuntime.Commit.data_content(%{"k" => "v"})
      refute Map.has_key?(plain, "describes")
    end
  end

  describe "block mint" do
    setup do
      TestKit.put_fakes()
      {:ok, _} = start_supervised(TestKit.Store)
      TestKit.Store.reset()
      dir = TestKit.tmp_dir()
      Enum.each(TestKit.children(dir), &start_supervised!/1)
      on_exit(fn -> TestKit.clear_fakes() end)
      :ok
    end

    test "genesis mints the foundation before the HQDM citation" do
      assert {:ok, genesis} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
      cot = ConcreteRuntime.Bootstrap.cot_index()
      assert is_binary(cot["foundation_did"])
      assert cot["foundation_did"] != cot["hqdm_did"]

      foundation = ConcreteRuntime.DataObjects.record(cot["foundation_did"])
      assert ConcreteRuntime.Foundation.recognizes?(foundation.payload)

      citation = ConcreteRuntime.Foundation.class_of_class_citation(foundation.payload)
      hqdm = ConcreteRuntime.DataObjects.record(cot["hqdm_did"])
      assert citation == %{"did" => hqdm.did, "cid" => hqdm.cid}

      ipfs = TestKit.FakeIPFS
      {:ok, live} = ConcreteRuntime.Commit.load(ipfs, foundation.cid)
      assert ConcreteRuntime.Commit.describes(live.content) == nil
      assert live.content["kind"] == "data"
      refute Map.has_key?(live.content["payload"], "describes")

      {:ok, parent} = ConcreteRuntime.Commit.load(ipfs, live.parent_cid)
      assert ConcreteRuntime.Foundation.class_of_class_citation(parent.content["payload"]) == nil
      assert ConcreteRuntime.Foundation.recognizes?(parent.content["payload"])

      leaf = leaf_text(genesis.principal.id, "foundation")
      pin = Enum.find(leaf.links, &(&1.did == cot["foundation_did"]))
      assert is_binary(pin.cid)
      # Create, the leaf, the link from G, then the class_of_class commit.
      assert {:ok, 3} = ConcreteRuntime.Commit.distance(ipfs, foundation.cid, pin.cid)

      any =
        Enum.find(ConcreteRuntime.Capabilities.objects(), &(&1.verb == "any"))

      assert any.holder == genesis.principal.id
      assert Enum.any?(any.meaning, &(&1["did"] == cot["foundation_did"]))
      assert Enum.any?(any.meaning, &(&1["did"] == cot["hqdm_did"]))
      assert Enum.any?(any.meaning, &(&1["did"] == cot["data_types_did"]))

      for did <- [cot["foundation_did"], cot["hqdm_did"]] do
        rec = ConcreteRuntime.DataObjects.record(did)
        assert Enum.any?(rec.links, &(&1.did == cot["g_did"]))
      end

      any_rec = ConcreteRuntime.DataObjects.record(any.did)
      assert Enum.any?(any_rec.links, &(&1.did == cot["d5"][genesis.principal.id]))

      {:ok, first} = ConcreteRuntime.Commit.load(ipfs, pin.cid)
      assert ConcreteRuntime.Foundation.class_of_class_citation(first.content["payload"]) == nil
      assert ConcreteRuntime.Commit.describes(first.content) == nil

      for did <- [cot["d1_did"], cot["hqdm_did"], hd(genesis.workspaces).data_did] do
        rec = ConcreteRuntime.DataObjects.record(did)
        {:ok, loaded} = ConcreteRuntime.Commit.load(ipfs, rec.cid)
        assert ConcreteRuntime.Commit.describes(loaded.content) == nil
      end

      types = ConcreteRuntime.DataObjects.record(cot["data_types_did"])
      assert ConcreteRuntime.DataTypes.defines?(types.payload, "Person")

      pattern =
        Enum.find(types.payload["triples"], fn triple ->
          triple["s"] == "data:PublicKey" and triple["p"] == "rdf:type" and is_map(triple["o"])
        end)

      assert pattern["o"] == %{"did" => hqdm.did, "cid" => hqdm.cid}

      person =
        Enum.find(ConcreteRuntime.DataObjects.records(), &(&1.payload["class"] == "Person"))

      {:ok, person_commit} = ConcreteRuntime.Commit.load(ipfs, person.cid)

      assert ConcreteRuntime.Commit.describes(person_commit.content) == %{
               "did" => types.did,
               "cid" => types.cid
             }

      assert {:ok, updated} =
               ConcreteRuntime.DataObjects.update(
                 genesis.principal.id,
                 person.did,
                 Map.put(person.payload, "note", "kept"),
                 person.links
               )

      {:ok, kept} = ConcreteRuntime.Commit.load(ipfs, updated.cid)

      assert ConcreteRuntime.Commit.describes(kept.content) == %{
               "did" => types.did,
               "cid" => types.cid
             }

      assert kept.content["payload"]["note"] == "kept"
      assert ConcreteRuntime.Directories.person_for_key(genesis.principal.id) == person.did

      assert {:ok, _} =
               ConcreteRuntime.DataObjects.create(
                 genesis.principal.id,
                 "PublicKey",
                 %{
                   "kind" => "individual",
                   "class" => "PublicKey",
                   "public_key" => genesis.principal.id,
                   "person" => "did:not-a-person"
                 },
                 [],
                 describes: %{"did" => hqdm.did, "cid" => hqdm.cid}
               )

      assert ConcreteRuntime.Directories.person_for_key(genesis.principal.id) == person.did

      menu =
        Enum.find(ConcreteRuntime.Capabilities.objects(), fn cap ->
          cap.verb == "run-workspace" and cap.resource == "menu"
        end)

      assert menu
      assert menu.holder == genesis.principal.id

      titles =
        ConcreteRuntime.Workspaces.list(genesis.principal.id)
        |> elem(1)
        |> Enum.map(& &1.title)

      assert "Introduce user" in titles
      assert "Write information" in titles
      assert "Discovery" in titles
      refute "Menu" in titles

      cap = ConcreteRuntime.DataObjects.record(any.did)
      {:ok, cap_commit} = ConcreteRuntime.Commit.load(ipfs, cap.cid)

      assert ConcreteRuntime.Commit.describes(cap_commit.content) == %{
               "did" => types.did,
               "cid" => types.cid
             }
    end
  end

  defp leaf_text(actor_id, text) do
    Enum.find_value(ConcreteRuntime.InfoObjects.all_dids(), fn did ->
      case ConcreteRuntime.InfoObjects.get(actor_id, did) do
        {:ok, %{content: ^text} = obj} -> obj
        _ -> nil
      end
    end)
  end
end
