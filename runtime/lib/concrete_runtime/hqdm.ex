defmodule ConcreteRuntime.Hqdm do
  @moduledoc """
  Ship HQDM with the node and mint it when a circle is founded.

  `full` (the code default) mints one DID per `hqdm:` name, rewrites those
  positions to the new DIDs, and stores the graph as one data object.
  `block` stores that same file as one data object and leaves the `hqdm:`
  names in place. `rdf:` and `rdfs:` stay IRIs in both modes.

  The graph object is the snapshot a later ontological reference pins.
  A Wendy-link leaf `hqdm` hangs it from G. Read holders are circle members.
  Only the bootstrap principal may replace it.
  """

  @chunk 32

  def source_path do
    Path.expand("../../../ontology/hqdm/hqdm-0.0.1-alpha.ttl", __DIR__)
  end

  def mint_mode do
    case Application.get_env(:concrete_runtime, :hqdm_mint) do
      :block -> :block
      :full -> :full
      _ -> if System.get_env("HQDM_MINT") == "block", do: :block, else: :full
    end
  end

  def publish(actor_id, g_did) when is_binary(actor_id) and is_binary(g_did) do
    with {:ok, doc} <- parse_file() do
      case mint_mode() do
        :block -> publish_block(actor_id, g_did, doc)
        :full -> publish_full(actor_id, g_did, doc)
      end
    end
  end

  def parse_file(path \\ source_path()) do
    case File.read(path) do
      {:ok, text} -> parse(text)
      {:error, reason} -> {:error, {:hqdm_unreadable, reason}}
    end
  end

  def parse(text) when is_binary(text) do
    text
    |> String.split(~r/\r?\n/)
    |> Enum.reduce({:ok, %{prefixes: %{}, triples: []}}, fn line, acc ->
      take_line(String.trim(line), acc)
    end)
    |> case do
      {:ok, doc} -> {:ok, %{doc | triples: Enum.reverse(doc.triples)}}
      {:error, _} = err -> err
    end
  end

  def hqdm_names(%{triples: triples}) do
    triples
    |> Enum.flat_map(fn %{s: s, p: p, o: o} -> [s, p, o] end)
    |> Enum.filter(&String.starts_with?(&1, "hqdm:"))
    |> Enum.map(fn "hqdm:" <> local -> local end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  def rewrite_triples(triples, by_name) when is_list(triples) and is_map(by_name) do
    Enum.map(triples, &rewrite_triple(&1, by_name))
  end

  defp publish_block(actor_id, g_did, doc) do
    with {:ok, graph} <- write_graph(actor_id, doc, %{}, "block"),
         :ok <- fasten(actor_id, graph.did),
         :ok <- hang(actor_id, g_did, graph.did) do
      {:ok, %{did: graph.did, mint: :block}}
    end
  end

  defp publish_full(actor_id, g_did, doc) do
    names = hqdm_names(doc)

    with {:ok, created} <- mint_names(actor_id, names),
         {:ok, staged} <- stage_names(actor_id, doc, created),
         :ok <- move_heads(staged),
         :ok <- store_all(staged),
         {:ok, graph} <- write_graph(actor_id, doc, staged, "full"),
         :ok <- fasten(actor_id, graph.did),
         :ok <- hang(actor_id, g_did, graph.did) do
      {:ok, %{did: graph.did, mint: :full}}
    end
  end

  defp mint_names(actor_id, names) do
    Enum.reduce_while(names, {:ok, %{}}, fn local, {:ok, acc} ->
      ConcreteRuntime.Progress.note("HQDM #{local}")

      case ConcreteRuntime.DataObjects.create(actor_id, "hqdm", %{"hqdm" => local}, []) do
        {:ok, rec} -> {:cont, {:ok, Map.put(acc, local, rec)}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp stage_names(actor_id, doc, created) do
    Enum.reduce_while(hqdm_names(doc), {:ok, %{}}, fn local, {:ok, acc} ->
      rec = Map.fetch!(created, local)
      payload = %{"hqdm" => local, "triples" => subject_triples(doc, local, created)}

      case ConcreteRuntime.DataObjects.stage_payload(actor_id, rec.did, payload) do
        {:ok, staged} -> {:cont, {:ok, Map.put(acc, local, staged)}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp subject_triples(doc, local, by_name) do
    doc.triples
    |> Enum.filter(&(&1.s == "hqdm:" <> local))
    |> rewrite_triples(by_name)
  end

  @doc false
  def move_heads(by_name) when is_map(by_name) do
    mod = identity()
    records = Map.values(by_name)
    iota = Enum.filter(records, &String.starts_with?(&1.did, "did:iota:"))

    cond do
      iota == [] ->
        :ok

      not function_exported?(mod, :update_heads, 1) ->
        :ok

      function_exported?(mod, :configured?, 0) and not mod.configured?() ->
        :ok

      true ->
        iota
        |> Enum.map(&head_pair/1)
        |> Enum.chunk_every(@chunk)
        |> Enum.reduce_while(:ok, fn chunk, :ok ->
          case mod.update_heads(chunk) do
            :ok -> {:cont, :ok}
            {:ok, _} -> {:cont, :ok}
            {:error, _} = err -> {:halt, err}
            other -> {:halt, {:error, other}}
          end
        end)
    end
  end

  defp head_pair(rec) do
    {rec.did, rec.cid,
     %{
       "controller_cap_id" => Map.get(rec, :controller_cap_id),
       "identity_object_id" => Map.get(rec, :identity_object_id)
     }}
  end

  defp store_all(by_name) do
    Enum.reduce_while(by_name, :ok, fn {_local, rec}, :ok ->
      case ConcreteRuntime.DataObjects.store_staged(rec) do
        :ok -> {:cont, :ok}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp write_graph(actor_id, doc, by_name, mint) do
    ConcreteRuntime.Progress.note("HQDM graph")

    payload = %{
      "kind" => "hqdm",
      "mint" => mint,
      "source" => "hqdm-0.0.1-alpha.ttl",
      "prefixes" => doc.prefixes,
      "names" => name_entries(doc, by_name, mint),
      "triples" => triple_entries(doc, by_name, mint)
    }

    ConcreteRuntime.DataObjects.create(actor_id, "hqdm", payload, [])
  end

  defp name_entries(doc, by_name, "full") do
    Enum.map(hqdm_names(doc), fn local ->
      rec = Map.fetch!(by_name, local)
      %{"local" => local, "did" => rec.did, "cid" => rec.cid}
    end)
  end

  defp name_entries(doc, _by_name, "block") do
    Enum.map(hqdm_names(doc), fn local -> %{"local" => local} end)
  end

  defp triple_entries(doc, by_name, "full"), do: rewrite_triples(doc.triples, by_name)

  defp triple_entries(doc, _by_name, "block") do
    Enum.map(doc.triples, fn %{s: s, p: p, o: o} -> %{"s" => s, "p" => p, "o" => o} end)
  end

  defp fasten(actor_id, graph_did) do
    ConcreteRuntime.Progress.note("Leaf hqdm")

    case ConcreteRuntime.WendyLinks.leaf(actor_id, "hqdm", graph_did, everyone: true) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp hang(actor_id, g_did, graph_did) do
    ConcreteRuntime.Progress.note("Link hqdm")
    ConcreteRuntime.WendyLinks.from_circle(actor_id, g_did, graph_did)
  end

  defp rewrite_triple(%{s: s, p: p, o: o}, by_name) do
    %{
      "s" => rewrite_term(s, by_name),
      "p" => rewrite_term(p, by_name),
      "o" => rewrite_term(o, by_name)
    }
  end

  defp rewrite_term("hqdm:" <> local, by_name) do
    case Map.fetch(by_name, local) do
      {:ok, %{did: did}} when is_binary(did) -> did
      _ -> "hqdm:" <> local
    end
  end

  defp rewrite_term(other, _), do: other

  defp identity do
    Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)
  end

  defp take_line("", acc), do: acc
  defp take_line("#" <> _, acc), do: acc

  defp take_line("@prefix " <> rest, {:ok, doc}) do
    case Regex.run(~r/^([A-Za-z0-9_-]+):\s+<([^>]+)>\s*\.\s*$/, rest) do
      [_, name, uri] -> {:ok, %{doc | prefixes: Map.put(doc.prefixes, name, uri)}}
      _ -> {:error, :bad_prefix}
    end
  end

  defp take_line(_line, {:error, _} = err), do: err

  defp take_line(line, {:ok, doc}) do
    case Regex.run(~r/^(\S+)\s+(\S+)\s+(\S+)\s*\.\s*$/, line) do
      [_, s, p, o] -> {:ok, %{doc | triples: [%{s: s, p: p, o: o} | doc.triples]}}
      _ -> {:error, {:bad_triple, line}}
    end
  end
end
