defmodule ConcreteRuntime.Foundation do
  @moduledoc """
  Ship the foundation with the node and mint it before HQDM.

  The first commit is `ontology/foundation/foundation.ttl`: `Byte` and its
  256 members, sequence and position, `DataType`, and the meaning of a
  citation. `rdf:` and `rdfs:` stay IRIs. That commit does not name HQDM,
  and it carries no `describes`. It is the one new blob with no citation.
  A Wendy-link leaf `foundation` is how the circle recognizes the object.
  The circle index records it as `foundation_did`.

  After HQDM has been minted, a later commit adds one triple:
  `DataType rdf:type` the citation of `class_of_class`. On a full mint that
  citation is the class's own `{DID, commit CID}`. On a block mint the name
  has no DID of its own, so the citation is the HQDM graph commit, the
  minted statement of that name. The head move uses
  `ConcreteRuntime.Hqdm.move_heads/1`.

  Progress notes are `Foundation`, `Leaf foundation`, and
  `Foundation class_of_class`.
  """

  @source "foundation.ttl"

  def source_path do
    Path.expand("../../../ontology/foundation/#{@source}", __DIR__)
  end

  def parse_file(path \\ source_path()) do
    ConcreteRuntime.Hqdm.parse_file(path)
  end

  def publish(actor_id, g_did) when is_binary(actor_id) and is_binary(g_did) do
    with {:ok, doc} <- parse_file(),
         {:ok, graph} <- write_graph(actor_id, doc),
         :ok <- fasten(actor_id, graph.did),
         :ok <- hang(actor_id, g_did, graph.did) do
      {:ok, %{did: graph.did}}
    end
  end

  @doc """
  Second commit. Cites the minted HQDM `class_of_class` and moves that head
  with the same batch path the HQDM mint uses.
  """
  def cite_class_of_class(actor_id, foundation_did, hqdm_did)
      when is_binary(actor_id) and is_binary(foundation_did) and is_binary(hqdm_did) do
    ConcreteRuntime.Progress.note("Foundation class_of_class")

    with {:ok, citation} <- minted_class_of_class(hqdm_did),
         {:ok, staged} <- stage_citation(actor_id, foundation_did, citation),
         :ok <- ConcreteRuntime.Hqdm.move_heads(%{"foundation" => staged}),
         :ok <- ConcreteRuntime.DataObjects.store_staged(staged) do
      :ok
    end
  end

  @doc """
  True when this payload is the shipped foundation, including a later commit
  that has added the `class_of_class` citation.
  """
  def recognizes?(payload) when is_map(payload) do
    case parse_file() do
      {:ok, doc} ->
        payload["kind"] == "foundation" and payload["source"] == @source and
          MapSet.subset?(shipped_triples(doc), stored_triples(payload))

      _ ->
        false
    end
  end

  def recognizes?(_), do: false

  @doc """
  The `class_of_class` citation on a foundation payload, or nil on the first commit.
  """
  def class_of_class_citation(%{"triples" => triples}) when is_list(triples) do
    Enum.find_value(triples, fn
      %{"s" => "foundation:DataType", "p" => "rdf:type", "o" => %{"did" => did, "cid" => cid}}
      when is_binary(did) and is_binary(cid) and did != "" and cid != "" ->
        %{"did" => did, "cid" => cid}

      _ ->
        nil
    end)
  end

  def class_of_class_citation(_), do: nil

  defp write_graph(actor_id, doc) do
    ConcreteRuntime.Progress.note("Foundation")

    payload = %{
      "kind" => "foundation",
      "source" => @source,
      "prefixes" => doc.prefixes,
      "names" => Enum.map(foundation_names(doc), &%{"local" => &1}),
      "triples" =>
        Enum.map(doc.triples, fn %{s: s, p: p, o: o} -> %{"s" => s, "p" => p, "o" => o} end)
    }

    ConcreteRuntime.DataObjects.create(actor_id, "foundation", payload, [])
  end

  defp fasten(actor_id, foundation_did) do
    ConcreteRuntime.Progress.note("Leaf foundation")

    case ConcreteRuntime.WendyLinks.leaf(actor_id, "foundation", foundation_did, everyone: true) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp hang(actor_id, g_did, foundation_did) do
    ConcreteRuntime.Progress.note("Link foundation")
    ConcreteRuntime.WendyLinks.from_circle(actor_id, g_did, foundation_did)
  end

  defp stage_citation(actor_id, foundation_did, citation) do
    case ConcreteRuntime.DataObjects.record(foundation_did) do
      %{payload: payload} = _rec ->
        triple = %{
          "s" => "foundation:DataType",
          "p" => "rdf:type",
          "o" => ConcreteRuntime.Commit.citation(citation)
        }

        triples = Map.get(payload, "triples", [])
        next = Map.put(payload, "triples", triples ++ [triple])
        ConcreteRuntime.DataObjects.stage_payload(actor_id, foundation_did, next)

      _ ->
        {:error, :not_found}
    end
  end

  defp minted_class_of_class(hqdm_did) do
    case ConcreteRuntime.DataObjects.record(hqdm_did) do
      %{payload: %{"names" => names}} = graph when is_list(names) ->
        case Enum.find(names, &(&1["local"] == "class_of_class")) do
          %{"did" => did} when is_binary(did) and did != "" ->
            case ConcreteRuntime.DataObjects.record(did) do
              %{cid: cid} when is_binary(cid) and cid != "" ->
                {:ok, %{"did" => did, "cid" => cid}}

              _ ->
                {:error, :class_of_class_missing}
            end

          %{"local" => "class_of_class"} ->
            if is_binary(graph.did) and is_binary(graph.cid) and graph.cid != "" do
              {:ok, %{"did" => graph.did, "cid" => graph.cid}}
            else
              {:error, :class_of_class_missing}
            end

          _ ->
            {:error, :class_of_class_missing}
        end

      _ ->
        {:error, :hqdm_missing}
    end
  end

  defp foundation_names(%{triples: triples}) do
    triples
    |> Enum.flat_map(fn %{s: s, p: p, o: o} -> [s, p, o] end)
    |> Enum.filter(&String.starts_with?(&1, "foundation:"))
    |> Enum.map(fn "foundation:" <> local -> local end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp shipped_triples(doc) do
    MapSet.new(doc.triples, fn %{s: s, p: p, o: o} -> {s, p, o} end)
  end

  defp stored_triples(%{"triples" => triples}) when is_list(triples) do
    triples
    |> Enum.flat_map(fn
      %{"s" => s, "p" => p, "o" => o} when is_binary(s) and is_binary(p) and is_binary(o) ->
        [{s, p, o}]

      _ ->
        []
    end)
    |> MapSet.new()
  end

  defp stored_triples(_), do: MapSet.new()
end
