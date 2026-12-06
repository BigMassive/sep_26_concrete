defmodule ConcreteRuntime.ChainIndex do
  @moduledoc """
  Rebuilds this node's view of the Circle of Trust from the chain (ADR 0013).

  Started last, before HTTP, so a configured node does not serve a stale
  JSON index. When Identity is not configured it does nothing and the
  lab-DID files remain the store.
  """
  use GenServer
  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def rebuild do
    GenServer.call(__MODULE__, :rebuild, 120_000)
  end

  @impl true
  def init(_opts) do
    {:ok, %{}, {:continue, :rebuild}}
  end

  @impl true
  def handle_continue(:rebuild, state) do
    {:noreply, do_rebuild(state)}
  end

  @impl true
  def handle_call(:rebuild, _from, state) do
    {:reply, :ok, do_rebuild(state)}
  end

  @impl true
  def handle_info(:rebuild_later, state) do
    {:noreply, do_rebuild(state)}
  end

  defp do_rebuild(state) do
    case ConcreteRuntime.CotRoot.read() do
      :unconfigured ->
        Logger.warning(
          "chain rebuild skipped: identity unconfigured " <>
            "pkg=#{inspect(ConcreteRuntime.IotaIdentity.package_id())} " <>
            "env=#{inspect(System.get_env("IOTA_IDENTITY_PKG_ID"))}"
        )

        if state[:retried] do
          state
        else
          Process.send_after(self(), :rebuild_later, 2_000)
          Map.put(state, :retried, true)
        end

      {:ok, %{filled: false}} ->
        Logger.warning("chain rebuild skipped: root has no G")
        state

      {:ok, %{filled: true, g_did: g_did}} when is_binary(g_did) ->
        Logger.warning("chain rebuild walking #{g_did}")

        case walk(g_did) do
          {:ok, graph} ->
            ConcreteRuntime.InfoObjects.install(graph.info)
            ConcreteRuntime.DataObjects.install(graph.data)
            ConcreteRuntime.Workspaces.install(graph.workspaces)
            adopt_capabilities(graph.data)
            ConcreteRuntime.Bootstrap.replace_cot(graph.cot)
            Logger.warning("chain rebuild installed #{map_size(graph.cot)} index fields")
            Map.put(state, :cot, graph.cot)

          {:error, reason} ->
            Logger.error("chain rebuild failed: #{inspect(reason)}")
            Map.put(state, :error, reason)
        end

      {:error, reason} ->
        Logger.error("chain rebuild could not read the root: #{inspect(reason)}")
        Map.put(state, :error, reason)
    end
  end

  defp adopt_capabilities(data) do
    caps =
      Enum.flat_map(data, fn rec ->
        payload = rec.payload || %{}

        if payload["kind"] == "capability" do
          [
            %{
              id: rec.did,
              holder: payload["holder"],
              verb: payload["verb"],
              resource: payload["resource"] || "*",
              alpha: payload["alpha"] || 0,
              beta: payload["beta"] || 0,
              omega: payload["omega"] || 0,
              workspace_cid: payload["workspace_cid"],
              meaning: payload["meaning"] || []
            }
          ]
        else
          []
        end
      end)

    if caps != [] do
      ConcreteRuntime.Bootstrap.adopt_capabilities(caps)
    else
      :ok
    end
  end

  defp walk(g_did) do
    ipfs = Application.get_env(:concrete_runtime, :ipfs, ConcreteRuntime.IPFS)
    do_walk([g_did], MapSet.new(), [], ipfs)
  end

  defp do_walk([], _seen, nodes, _ipfs) do
    {:ok, assemble(nodes)}
  end

  defp do_walk([did | rest], seen, nodes, ipfs) do
    if MapSet.member?(seen, did) do
      do_walk(rest, seen, nodes, ipfs)
    else
      case load_node(did, ipfs) do
        {:ok, node} ->
          next = rest ++ neighbour_dids(node.loaded.links) ++ hqdm_name_dids(node)
          do_walk(next, MapSet.put(seen, did), [node | nodes], ipfs)

        {:error, reason} ->
          {:error, {:chain_walk_failed, did, reason}}
      end
    end
  end

  defp load_node(did, ipfs) do
    with {:ok, resolved} <- identity().resolve(did),
         {:ok, head} <- ConcreteRuntime.IotaIdentity.on_chain_head_cid(resolved),
         {:ok, loaded} <- ConcreteRuntime.Commit.load(ipfs, head) do
      oid = object_id(did)

      {:ok,
       %{
         did: did,
         head: head,
         loaded: loaded,
         identity_object_id: oid,
         controller_cap_id: cap_for(oid),
         info?: loaded.read != nil
       }}
    end
  end

  defp hqdm_name_dids(%{loaded: %{content: %{"payload" => %{"kind" => "hqdm", "names" => names}}}})
       when is_list(names) do
    Enum.flat_map(names, fn
      %{"did" => did} when is_binary(did) and did != "" -> [did]
      _ -> []
    end)
  end

  defp hqdm_name_dids(_), do: []

  defp neighbour_dids(entries) do
    entries
    |> Enum.flat_map(fn entry ->
      [entry.wendy | Enum.map(entry.ends, & &1.did)]
    end)
    |> Enum.reject(&(&1 in [nil, ""]))
  end

  defp assemble(nodes) do
    info = Enum.filter(nodes, & &1.info?)
    data = Enum.reject(nodes, & &1.info?)
    by_did = Map.new(nodes, &{&1.did, &1})

    cot = %{
      "g_did" => leaf_target(info, "G") || first_text(info, "Circle of Trust"),
      "d1_did" => leaf_target(info, "d1"),
      "d2_did" => leaf_target(info, "d2"),
      "d3_did" => leaf_target(info, "d3"),
      "d4_did" => leaf_target(info, "d4"),
      "d5" => d5_map(info, by_did),
      "hqdm_did" => leaf_target(info, "hqdm"),
      "foundation_did" => leaf_target(info, "foundation"),
      "data_types_did" => leaf_target(info, "data-types")
    }

    cot = %{cot | "g_did" => cot["g_did"] || g_from_circle(info)}

    %{
      info: Enum.map(info, &info_record/1),
      data: Enum.map(data, &data_record/1),
      workspaces: workspaces(info, by_did),
      cot: cot
    }
  end

  defp g_from_circle(info) do
    Enum.find_value(info, fn node ->
      if node.loaded.content["text"] == "Circle of Trust", do: node.did
    end)
  end

  defp first_text(info, text) do
    Enum.find_value(info, fn node ->
      if node.loaded.content["text"] == text, do: node.did
    end)
  end

  defp leaf_target(info, name) do
    Enum.find_value(info, fn node ->
      if node.loaded.content["text"] == name do
        case node.loaded.links do
          [%{ends: [%{did: did} | _]} | _] -> did
          _ -> nil
        end
      end
    end)
  end

  defp d5_map(info, by_did) do
    info
    |> Enum.filter(&(&1.loaded.content["text"] == "d5"))
    |> Enum.reduce(%{}, fn node, acc ->
      case node.loaded.links do
        [%{ends: [%{did: did} | _]} | _] ->
          payload = by_did[did] && by_did[did].loaded.content["payload"]
          key = payload && (payload["public_key"] || payload[:public_key])
          if is_binary(key), do: Map.put(acc, key, did), else: acc

        _ ->
          acc
      end
    end)
  end

  defp workspaces(info, by_did) do
    info
    |> Enum.filter(fn node ->
      text = node.loaded.content["text"] || ""
      String.starts_with?(text, "workspace-title-")
    end)
    |> Enum.map(fn leaf ->
      id = String.replace_prefix(leaf.loaded.content["text"], "workspace-title-", "")
      title = title_node(leaf, by_did) || leaf
      data_did = linked_data(title, by_did)
      data = data_did && by_did[data_did]
      payload = data && data.loaded.content["payload"]

      %{
        id: id,
        data_did: data_did,
        data_cid: data && data.head,
        title_did: title.did,
        locked: payload && payload["locked"] == true,
        system: false,
        layout: (payload && payload["layout"]) || %{}
      }
    end)
    |> Enum.reject(&is_nil(&1.data_did))
  end

  defp title_node(leaf, by_did) do
    leaf.loaded.links
    |> Enum.flat_map(fn entry -> Enum.map(entry.ends, & &1.did) end)
    |> Enum.find_value(fn did ->
      other = by_did[did]
      if other && other.info?, do: other
    end)
  end

  defp linked_data(node, by_did) do
    node.loaded.links
    |> Enum.flat_map(fn entry ->
      [entry.wendy | Enum.map(entry.ends, & &1.did)]
    end)
    |> Enum.find(fn did ->
      other = by_did[did]
      other && not other.info?
    end)
  end

  defp info_record(node) do
    loaded = node.loaded

    %{
      did: node.did,
      iota_did: node.did,
      identity_object_id: node.identity_object_id,
      controller_cap_id: node.controller_cap_id,
      head_cid: node.head,
      content: loaded.content["text"] || "",
      read_entries: loaded.read || [],
      write_entries: loaded.write || [],
      entries: loaded.links,
      links: ConcreteRuntime.Commit.project_links(loaded.links, node.did),
      created_at: nil,
      updated_at: nil
    }
  end

  defp data_record(node) do
    loaded = node.loaded
    holders = ConcreteRuntime.DataObjects.holders_for(node.did)

    %{
      did: node.did,
      iota_did: node.did,
      identity_object_id: node.identity_object_id,
      controller_cap_id: node.controller_cap_id,
      cid: node.head,
      payload: loaded.content["payload"] || %{},
      describes: ConcreteRuntime.Commit.describes(loaded.content),
      entries: loaded.links,
      links: ConcreteRuntime.Commit.project_links(loaded.links, node.did),
      read_holders: holders.read,
      write_holders: holders.write
    }
  end

  defp cap_for(nil), do: nil

  defp cap_for(object_id) do
    case ConcreteRuntime.IotaIdentity.lookup_controller_cap(object_id) do
      {:ok, cap} -> cap
      _ -> nil
    end
  end

  defp object_id("did:iota:" <> rest) do
    case String.split(rest, ":") do
      [_chain, id] -> id
      _ -> nil
    end
  end

  defp object_id(_), do: nil

  defp identity do
    Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)
  end
end
