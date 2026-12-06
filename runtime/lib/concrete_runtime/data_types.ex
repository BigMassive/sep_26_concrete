defmodule ConcreteRuntime.DataTypes do
  @moduledoc """
  The data-type block minted after the foundation and HQDM (ADR 0014, ADR 0015).

  One object, on both mint modes. `foundation:`, `data:`, `rdf:`, and `rdfs:`
  stay IRIs. An `hqdm:` term is rewritten to a citation: the HQDM graph on a
  block mint, and that name's own `{DID, commit CID}` on a full mint. The
  payload also cites the foundation commit and the HQDM commit that were
  current when the block was written.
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

  @doc """
  Whether this data-type payload defines `class` as a `foundation:DataType`.
  """
  def defines?(%{"kind" => "data-types", "triples" => triples}, class)
      when is_binary(class) and is_list(triples) do
    Enum.any?(triples, fn
      %{"s" => "data:" <> name, "p" => "rdf:type", "o" => "foundation:DataType"} ->
        name == class

      _ ->
        false
    end)
  end

  def defines?(_, _), do: false

  @doc """
  Whether the commit a citation names is a data-type block that defines `class`.
  The cited CID is the commit, including when the name's live head has moved on.
  """
  def defines_citation?(%{"cid" => cid}, class) when is_binary(cid) and is_binary(class) do
    ipfs = Application.get_env(:concrete_runtime, :ipfs, ConcreteRuntime.IPFS)

    case ConcreteRuntime.Commit.load(ipfs, cid) do
      {:ok, %{content: %{"payload" => payload}}} -> defines?(payload, class)
      _ -> false
    end
  end

  def defines_citation?(_, _), do: false

  defp write_graph(actor_id, doc, foundation_did, hqdm_did) do
    ConcreteRuntime.Progress.note("Data types")
    hqdm = is_binary(hqdm_did) && ConcreteRuntime.DataObjects.record(hqdm_did)

    payload = %{
      "kind" => "data-types",
      "source" => @source,
      "prefixes" => doc.prefixes,
      "triples" =>
        Enum.map(doc.triples, fn %{s: s, p: p, o: o} ->
          %{"s" => cite_term(s, hqdm), "p" => cite_term(p, hqdm), "o" => cite_term(o, hqdm)}
        end),
      "foundation" => citation(foundation_did),
      "hqdm" => citation(hqdm_did)
    }

    ConcreteRuntime.DataObjects.create(actor_id, "data-types", payload, [])
  end

  defp cite_term("hqdm:" <> local, %{did: did, cid: cid, payload: payload})
       when is_binary(did) and is_binary(cid) do
    case payload["mint"] do
      "full" ->
        name_citation(payload["names"], local) || ConcreteRuntime.Commit.citation(did, cid)

      _ ->
        ConcreteRuntime.Commit.citation(did, cid)
    end
  end

  defp cite_term(other, _), do: other

  defp name_citation(names, local) when is_list(names) do
    case Enum.find(names, &(&1["local"] == local)) do
      %{"did" => did, "cid" => cid}
      when is_binary(did) and did != "" and is_binary(cid) and cid != "" ->
        ConcreteRuntime.Commit.citation(did, cid)

      %{"did" => did} when is_binary(did) and did != "" ->
        case ConcreteRuntime.DataObjects.record(did) do
          %{cid: cid} when is_binary(cid) and cid != "" ->
            ConcreteRuntime.Commit.citation(did, cid)

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  defp name_citation(_, _), do: nil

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
