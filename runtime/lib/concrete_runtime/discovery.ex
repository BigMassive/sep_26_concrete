defmodule ConcreteRuntime.Discovery do
  @moduledoc """
  Naive OTP walk from D5[user] (and G if linked).

  The picture is the full mesh of data, information, and Wendy-link objects.
  A Wendy-link is information. An edge is drawn only when the walk visits
  that Wendy-link, and it runs from the Wendy-link to each pinned end.
  `version_distance` is the parent-step count from that end's live head back
  to the pinned commit. Godot does not walk the chain. Information the
  principal may not read is omitted, payload bytes stay off the graph, and
  an information title is the first line of its text.
  """

  def walk(principal_id) when is_binary(principal_id) do
    with {:ok, _, _} <-
           ConcreteRuntime.Bootstrap.authorize(principal_id, "run-workspace", "discovery") do
      cot = ConcreteRuntime.Bootstrap.cot_index()
      d5_map = cot["d5"] || %{}
      start = d5_map[principal_id] || cot["g_did"]

      if is_binary(start) do
        {:ok, bfs(start, principal_id)}
      else
        {:ok, %{nodes: [], edges: []}}
      end
    end
  end

  defp bfs(start, actor_id) do
    {nodes, edges, _} = do_bfs([start], MapSet.new(), [], [], actor_id)
    %{nodes: nodes, edges: edges}
  end

  defp do_bfs([], _seen, nodes, edges, _actor), do: {nodes, edges, :ok}

  defp do_bfs([did | rest], seen, nodes, edges, actor_id) do
    if MapSet.member?(seen, did) do
      do_bfs(rest, seen, nodes, edges, actor_id)
    else
      seen = MapSet.put(seen, did)

      case describe(did, actor_id) do
        {:ok, node, entries} ->
          new_edges = edges_from(did, entries)
          next = rest ++ neighbour_dids(entries)
          do_bfs(next, seen, nodes ++ [node], edges ++ new_edges, actor_id)

        :missing ->
          do_bfs(rest, seen, nodes, edges, actor_id)
      end
    end
  end

  defp edges_from(did, entries) do
    entries
    |> Enum.filter(&(&1.wendy == did))
    |> Enum.flat_map(fn entry ->
      Enum.map(entry.ends, fn ending ->
        %{
          from: did,
          to: ending.did,
          kind: "wendy-link",
          version_distance: version_distance(ending.did, ending.cid)
        }
        |> put_point(Map.get(ending, :point))
      end)
    end)
  end

  defp put_point(edge, nil), do: edge
  defp put_point(edge, point), do: Map.put(edge, :point, point)

  defp neighbour_dids(entries) do
    Enum.flat_map(entries, fn entry ->
      [entry.wendy | Enum.map(entry.ends, & &1.did)]
    end)
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  defp version_distance(did, pinned) do
    case ConcreteRuntime.Commit.distance(ipfs(), live_head(did), pinned) do
      {:ok, n} when is_integer(n) -> n
      _ -> 4
    end
  end

  defp live_head(did) do
    cond do
      rec = ConcreteRuntime.DataObjects.record(did) ->
        rec.cid

      obj = ConcreteRuntime.InfoObjects.index_get(did) ->
        case ConcreteRuntime.InfoObjects.head_for_read(obj) do
          {:ok, cid, _} -> cid
          _ -> nil
        end

      true ->
        nil
    end
  end

  defp describe(did, actor_id) do
    case ConcreteRuntime.DataObjects.record(did) do
      rec when is_map(rec) ->
        {:ok,
         %{
           did: rec.did,
           title: "",
           kind: "data",
           marker: true,
           linkable: ConcreteRuntime.DataObjects.link_permitted?(actor_id, rec) == :ok
         }, Map.get(rec, :entries) || []}

      _ ->
        case ConcreteRuntime.InfoObjects.index_get(did) do
          nil ->
            :missing

          obj ->
            if info_readable?(obj, actor_id) do
              text = info_text(obj)
              entries = Map.get(obj, :entries) || []

              {:ok,
               %{
                 did: info_did(obj),
                 title: ConcreteRuntime.Commit.title_from_text(text),
                 kind: if(wendy_object?(obj, entries), do: "wendy-link", else: "info"),
                 marker: false,
                 linkable: ConcreteRuntime.InfoObjects.link_permitted?(obj, actor_id) == :ok
               }, entries}
            else
              :missing
            end
        end
    end
  end

  defp info_text(obj) do
    case ConcreteRuntime.InfoObjects.head_for_read(obj) do
      {:ok, cid, _} ->
        case ConcreteRuntime.Commit.load(ipfs(), cid) do
          {:ok, loaded} -> loaded.content["text"] || ""
          _ -> ""
        end

      _ ->
        ""
    end
  end

  defp wendy_object?(obj, entries) do
    self = info_did(obj)
    Enum.any?(entries, &(is_map(&1) and &1.wendy == self))
  end

  defp info_readable?(obj, actor_id) do
    entries = Map.get(obj, :read_entries) || []

    match?({:ok, _, _}, ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate")) or
      ConcreteRuntime.AccessEntries.allows?(entries, actor_id)
  end

  defp info_did(obj) do
    case Map.get(obj, :iota_did) do
      did when is_binary(did) and did != "" -> did
      _ -> obj.did
    end
  end

  defp ipfs do
    Application.get_env(:concrete_runtime, :ipfs, ConcreteRuntime.IPFS)
  end
end
