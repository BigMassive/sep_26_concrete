defmodule ConcreteRuntime.HqdmTest do
  use ExUnit.Case, async: false

  alias ConcreteRuntime.TestKit

  defmodule CountingIdentity do
    def start_link(_) do
      Agent.start_link(fn -> %{creates: 0, head_moves: 0, heads: %{}} end, name: __MODULE__)
    end

    def configured?, do: true

    def create_and_publish(opts) do
      cid = Keyword.get(opts, :head_cid)

      n =
        Agent.get_and_update(__MODULE__, fn s ->
          n = s.creates + 1
          hex = n |> Integer.to_string(16) |> String.pad_leading(4, "0")
          did = "did:iota:test:0x#{hex}"
          {n, %{s | creates: n, heads: Map.put(s.heads, did, cid)}}
        end)

      hex = n |> Integer.to_string(16) |> String.pad_leading(4, "0")

      {:ok,
       %{
         did: "did:iota:test:0x#{hex}",
         identity_object_id: "0xobj#{hex}",
         controller_cap_id: "0xcap#{hex}"
       }}
    end

    def require_on_chain_head(_did, _cid), do: :ok

    def resolve(did) do
      case Agent.get(__MODULE__, &Map.get(&1.heads, did)) do
        cid when is_binary(cid) and cid != "" ->
          {:ok, %{head_source: "on_chain", head_cid: cid}}

        _ ->
          {:error, :not_found}
      end
    end

    def update_heads(pairs) when is_list(pairs) do
      Agent.update(__MODULE__, fn s ->
        heads =
          Enum.reduce(pairs, s.heads, fn
            {did, cid, _meta}, acc -> Map.put(acc, did, cid)
            {did, cid}, acc -> Map.put(acc, did, cid)
          end)

        %{s | heads: heads, head_moves: s.head_moves + length(pairs)}
      end)

      :ok
    end

    def stats, do: Agent.get(__MODULE__, fn s -> Map.take(s, [:creates, :head_moves]) end)
  end

  defmodule PermissiveRoot do
    def allow_genesis?, do: :ok
    def commit(_), do: :ok
  end

  test "parses the shipped HQDM file" do
    assert {:ok, doc} = ConcreteRuntime.Hqdm.parse_file()
    assert doc.prefixes["hqdm"] == "https://hqdmtop.github.io/hqdm#"
    assert length(doc.triples) == 1094
    assert length(ConcreteRuntime.Hqdm.hqdm_names(doc)) == 489

    preds = doc.triples |> Enum.map(& &1.p) |> Enum.uniq() |> Enum.sort()
    assert preds == ["rdf:type", "rdfs:domain", "rdfs:range", "rdfs:subClassOf"]
  end

  test "rewrites an hqdm name to a DID and leaves rdfs in place" do
    triples = [%{s: "hqdm:activity", p: "rdfs:subClassOf", o: "hqdm:thing"}]

    by_name = %{
      "activity" => %{did: "did:iota:test:0x1"},
      "thing" => %{did: "did:iota:test:0x2"}
    }

    assert [
             %{
               "s" => "did:iota:test:0x1",
               "p" => "rdfs:subClassOf",
               "o" => "did:iota:test:0x2"
             }
           ] = ConcreteRuntime.Hqdm.rewrite_triples(triples, by_name)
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

    test "genesis stores one graph and keeps hqdm names" do
      assert {:ok, _} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
      cot = ConcreteRuntime.Bootstrap.cot_index()
      assert is_binary(cot["hqdm_did"])

      graph = ConcreteRuntime.DataObjects.record(cot["hqdm_did"])
      assert graph.payload["kind"] == "hqdm"
      assert graph.payload["mint"] == "block"
      assert length(graph.payload["names"]) == 489
      assert length(graph.payload["triples"]) == 1094
      refute Map.has_key?(hd(graph.payload["names"]), "did")

      sample = Enum.find(graph.payload["triples"], &(&1["p"] == "rdfs:subClassOf"))
      assert String.starts_with?(sample["s"], "hqdm:")
      assert sample["p"] == "rdfs:subClassOf"
      assert String.starts_with?(sample["o"], "hqdm:")
    end
  end

  describe "full mint" do
    @describetag timeout: 180_000

    setup do
      TestKit.put_fakes()
      Application.put_env(:concrete_runtime, :iota_identity, CountingIdentity)
      Application.put_env(:concrete_runtime, :cot_root, PermissiveRoot)
      Application.put_env(:concrete_runtime, :hqdm_mint, :full)
      {:ok, _} = start_supervised(TestKit.Store)
      TestKit.Store.reset()

      start_supervised!(%{
        id: CountingIdentity,
        start: {CountingIdentity, :start_link, [[]]}
      })

      dir = TestKit.tmp_dir()
      Enum.each(TestKit.children(dir), &start_supervised!/1)
      on_exit(fn -> TestKit.clear_fakes() end)

      {:ok, helen} = ConcreteRuntime.Bootstrap.begin_genesis(TestKit.helen_attrs())
      :ok = ConcreteRuntime.Vault.ensure_import(helen.id, "helen-paper-sk")
      %{helen: helen}
    end

    test "mints one DID per HQDM name and rewrites those positions", %{helen: helen} do
      before = CountingIdentity.stats()
      assert {:ok, %{did: did, mint: :full}} = ConcreteRuntime.Hqdm.publish(helen.id, "g")
      after_stats = CountingIdentity.stats()

      # 489 name objects, the graph, and the hqdm leaf.
      assert after_stats.creates - before.creates == 491
      # Those 489 name commits, then the leaf and the graph when the link is saved.
      assert after_stats.head_moves - before.head_moves == 491

      graph = ConcreteRuntime.DataObjects.record(did)
      assert graph.payload["mint"] == "full"
      assert length(graph.payload["names"]) == 489
      assert length(graph.payload["triples"]) == 1094

      sample = Enum.find(graph.payload["triples"], &(&1["p"] == "rdfs:subClassOf"))
      assert String.starts_with?(sample["s"], "did:iota:")
      assert sample["p"] == "rdfs:subClassOf"
      assert String.starts_with?(sample["o"], "did:iota:")

      activity = Enum.find(graph.payload["names"], &(&1["local"] == "activity"))
      rec = ConcreteRuntime.DataObjects.record(activity["did"])
      assert rec.cid == activity["cid"]
      assert rec.payload["hqdm"] == "activity"

      assert {:ok, %{did: foundation_did}} =
               ConcreteRuntime.Foundation.publish(helen.id, "g")

      assert :ok =
               ConcreteRuntime.Foundation.cite_class_of_class(helen.id, foundation_did, did)

      foundation = ConcreteRuntime.DataObjects.record(foundation_did)
      citation = ConcreteRuntime.Foundation.class_of_class_citation(foundation.payload)
      class = Enum.find(graph.payload["names"], &(&1["local"] == "class_of_class"))
      class_rec = ConcreteRuntime.DataObjects.record(class["did"])
      assert citation == %{"did" => class["did"], "cid" => class_rec.cid}
      assert citation["did"] != did

      named = Enum.find(rec.payload["triples"], &(&1["p"] == "rdfs:subClassOf"))
      assert String.starts_with?(named["s"], "did:iota:")
      assert named["p"] == "rdfs:subClassOf"
      assert String.starts_with?(named["o"], "did:iota:")

      assert {:ok, %{did: types_did}} =
               ConcreteRuntime.DataTypes.publish(helen.id, "g", foundation_did, did)

      types = ConcreteRuntime.DataObjects.record(types_did)
      pattern_name = Enum.find(graph.payload["names"], &(&1["local"] == "pattern"))
      pattern_rec = ConcreteRuntime.DataObjects.record(pattern_name["did"])

      pattern =
        Enum.find(types.payload["triples"], fn triple ->
          triple["s"] == "data:PublicKey" and triple["p"] == "rdf:type" and is_map(triple["o"])
        end)

      assert pattern["o"] == %{"did" => pattern_name["did"], "cid" => pattern_rec.cid}
      assert pattern["o"]["did"] != did
      assert ConcreteRuntime.DataTypes.defines?(types.payload, "Capability")
    end
  end
end
