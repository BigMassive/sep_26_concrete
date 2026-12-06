defmodule ConcreteRuntime.DataTypes do
  @moduledoc """
  The data-type block minted after the foundation and HQDM (ADR 0014, ADR 0015).

  One object, on both mint modes. `foundation:` and `hqdm:` stay IRIs in the
  triples. The payload also cites the foundation commit and the HQDM commit
  that were current when the block was written.
  """

  @source "data-types.ttl"

  def source_path do
    Path.expand("../../../ontology/data-types/#{@source}", __DIR__)
  end

  def parse_file(path \\ source_path()) do
    ConcreteRuntime.Hqdm.parse_file(path)
  end

  def publish(actor_id, g_did, foundation_did, hqdm_did)
      when is_binary(actor_id) and is_binary(g_did) do
    with {:ok, doc} <- parse_file(),
         {:ok, graph} <- write_graph(actor_id, doc, foundation_did, hqdm_did),
         :ok <- fasten(actor_id, graph.did),
         :ok <- hang(actor_id, g_did, graph.did) do
      {:ok, %{did: graph.did, cid: ConcreteRuntime.DataObjects.record(graph.did).cid}}
    end
  end

  defp write_graph(actor_id, doc, foundation_did, hqdm_did) do
    ConcreteRuntime.Progress.note("Data types")

    payload = %{
      "kind" => "data-types",
      "source" => @source,
      "prefixes" => doc.prefixes,
      "triples" =>
        Enum.map(doc.triples, fn %{s: s, p: p, o: o} -> %{"s" => s, "p" => p, "o" => o} end),
      "foundation" => citation(foundation_did),
      "hqdm" => citation(hqdm_did)
    }

    ConcreteRuntime.DataObjects.create(actor_id, "data-types", payload, [])
  end

  defp citation(did) when is_binary(did) do
    rec = ConcreteRuntime.DataObjects.record(did)
    %{"did" => did, "cid" => rec.cid}
  end

  defp citation(_), do: nil

  defp fasten(actor_id, did) do
    ConcreteRuntime.Progress.note("Leaf data-types")

    case ConcreteRuntime.WendyLinks.leaf(actor_id, "data-types", did, everyone: true) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp hang(actor_id, g_did, did) do
    ConcreteRuntime.Progress.note("Link data-types")
    ConcreteRuntime.WendyLinks.from_circle(actor_id, g_did, did)
  end
end
