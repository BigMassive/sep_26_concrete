defmodule ConcreteRuntime.WendyLinks do
  @moduledoc """
  Mint a Wendy-link information object and the background entries on its
  ends (ADR 0011).

  IPFS commits are written by the info and data modules as they move each
  head. If a later end cannot take the entry, heads that already moved are
  put back to the commit that was current. The refused DID is named.
  """

  def leaf(actor_id, text, end_did, opts \\ []) when is_binary(text) and is_binary(end_did) do
    everyone = Keyword.get(opts, :everyone, false)

    with :ok <- precheck(actor_id, end_did),
         {:ok, pinned} <- head_of(end_did) do
      snap = snapshot(end_did)

      case create_w(actor_id, text, everyone) do
        {:ok, w} ->
          entry = %{
            wendy: w.did,
            ends: [end_map(end_did, pinned, Keyword.get(opts, :points, %{}))]
          }

          case fasten(actor_id, w, entry, [{end_did, snap}]) do
            :ok -> {:ok, w}
            {:error, reason} -> {:error, reason}
          end

        {:error, {:link_refused, _, _} = reason} ->
          {:error, reason}

        {:error, reason} ->
          {:error, {:link_refused, end_did, reason}}
      end
    else
      {:error, {:link_refused, _, _} = reason} ->
        {:error, reason}

      {:error, reason} ->
        {:error, {:link_refused, end_did, reason}}
    end
  end

  @doc """
  Relate `member_did` from the circle root when that root is already an
  information object. A caller that has not minted G yet is left alone.
  """
  def from_circle(actor_id, g_did, member_did)
      when is_binary(actor_id) and is_binary(g_did) and is_binary(member_did) do
    if is_map(ConcreteRuntime.InfoObjects.index_get(g_did)) do
      case relate(actor_id, g_did, member_did, everyone: true) do
        {:ok, _} -> :ok
        {:error, _} = err -> err
      end
    else
      :ok
    end
  end

  def relate(actor_id, left_did, right_did, opts \\ [])
      when is_binary(left_did) and is_binary(right_did) do
    everyone = Keyword.get(opts, :everyone, false)
    points = Keyword.get(opts, :points, %{})
    background = Keyword.get(opts, :background, :both)

    with :ok <- precheck(actor_id, left_did),
         :ok <- precheck(actor_id, right_did),
         {:ok, left_pin} <- head_of(left_did),
         {:ok, right_pin} <- head_of(right_did) do
      left_snap = snapshot(left_did)
      right_snap = snapshot(right_did)

      case create_w(actor_id, "", everyone) do
        {:ok, w} ->
          entry = %{
            wendy: w.did,
            ends: [
              end_map(left_did, left_pin, points),
              end_map(right_did, right_pin, points)
            ]
          }

          snaps = background_snaps(background, left_did, left_snap, right_did, right_snap)

          case fasten(actor_id, w, entry, snaps, background) do
            :ok -> {:ok, w}
            {:error, reason} -> {:error, reason}
          end

        {:error, {:link_refused, _, _} = reason} ->
          {:error, reason}

        {:error, reason} ->
          {:error, {:link_refused, right_did, reason}}
      end
    else
      {:error, {:link_refused, _, _} = reason} ->
        {:error, reason}

      {:error, reason} ->
        {:error, {:link_refused, right_did, reason}}
    end
  end

  defp create_w(actor_id, text, everyone) do
    read =
      [%{kind: :principal, id: actor_id}] ++
        if(everyone, do: [ConcreteRuntime.AccessEntries.everyone()], else: [])

    ConcreteRuntime.InfoObjects.create(actor_id, text,
      read_entries: read,
      write_entries: [%{kind: :principal, id: actor_id}]
    )
  end

  defp fasten(actor_id, w, entry, snaps, background \\ :both) do
    ConcreteRuntime.Progress.note("Saving link")

    with {:ok, foreground} <-
           ConcreteRuntime.InfoObjects.stage_replace_links(actor_id, w.did, [entry]),
         {:ok, ends} <- stage_ends(actor_id, entry, background),
         :ok <- push_chain([foreground | ends]),
         :ok <- store_plan(foreground),
         :ok <- store_plans(ends) do
      :ok
    else
      {:error, {:link_refused, _, _} = reason} ->
        Enum.each(snaps, fn {did, snap} -> revert(did, snap) end)
        drop_info(w.did)
        {:error, reason}

      {:error, reason} ->
        Enum.each(snaps, fn {did, snap} -> revert(did, snap) end)
        drop_info(w.did)
        {:error, {:link_refused, w.did, reason}}
    end
  end

  defp stage_ends(actor_id, entry, background) do
    Enum.reduce_while(background_ends(entry, background), {:ok, []}, fn ending, {:ok, plans} ->
      case stage_end(actor_id, ending.did, entry) do
        {:ok, plan} -> {:cont, {:ok, plans ++ [plan]}}
        {:error, reason} -> {:halt, {:error, {:link_refused, ending.did, reason}}}
      end
    end)
  end

  defp stage_end(actor_id, did, entry) do
    if ConcreteRuntime.DataObjects.record(did) do
      ConcreteRuntime.DataObjects.stage_append_wendy(actor_id, did, entry)
    else
      ConcreteRuntime.InfoObjects.stage_append_wendy(actor_id, did, entry)
    end
  end

  defp push_chain(plans) do
    mod = Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)

    pairs =
      Enum.map(plans, fn %{did: did, head_cid: cid, record: rec} ->
        {did, cid,
         %{
           "controller_cap_id" => Map.get(rec, :controller_cap_id),
           "identity_object_id" => Map.get(rec, :identity_object_id)
         }}
      end)

    cond do
      function_exported?(mod, :update_heads, 1) and mod.configured?() ->
        case mod.update_heads(pairs) do
          :ok -> :ok
          {:ok, _} -> :ok
          {:error, reason} -> {:error, reason}
        end

      true ->
        :ok
    end
  end

  defp store_plans(plans) do
    Enum.reduce_while(plans, :ok, fn plan, :ok ->
      case store_plan(plan) do
        :ok -> {:cont, :ok}
        other -> {:halt, other}
      end
    end)
  end

  defp store_plan(%{record: record}) do
    result =
      if Map.get(record, :kind) == "data" do
        ConcreteRuntime.DataObjects.store_staged(record)
      else
        ConcreteRuntime.InfoObjects.store_staged(record)
      end

    case result do
      :ok -> :ok
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp end_map(did, cid, points) do
    base = %{did: did, cid: cid}

    case point_for(points, did) do
      nil -> base
      point -> Map.put(base, :point, point)
    end
  end

  defp point_for(points, did) when is_map(points), do: Map.get(points, did)
  defp point_for(_, _), do: nil

  defp background_ends(entry, :left), do: Enum.take(entry.ends, 1)
  defp background_ends(entry, :right), do: Enum.take(entry.ends, -1)
  defp background_ends(entry, _), do: entry.ends

  defp background_snaps(:left, left_did, left_snap, _right_did, _right_snap),
    do: [{left_did, left_snap}]

  defp background_snaps(:right, _left_did, _left_snap, right_did, right_snap),
    do: [{right_did, right_snap}]

  defp background_snaps(_, left_did, left_snap, right_did, right_snap),
    do: [{left_did, left_snap}, {right_did, right_snap}]

  defp precheck(actor_id, did) do
    cond do
      rec = ConcreteRuntime.DataObjects.record(did) ->
        ConcreteRuntime.DataObjects.link_permitted?(actor_id, rec)

      obj = ConcreteRuntime.InfoObjects.index_get(did) ->
        ConcreteRuntime.InfoObjects.link_permitted?(obj, actor_id)

      true ->
        {:error, {:link_refused, did, :not_found}}
    end
  end

  defp snapshot(did) do
    if ConcreteRuntime.DataObjects.record(did) do
      {:data, ConcreteRuntime.DataObjects.snapshot(did)}
    else
      {:info, ConcreteRuntime.InfoObjects.snapshot(did)}
    end
  end

  defp revert(_did, {:data, rec}) when is_map(rec), do: ConcreteRuntime.DataObjects.restore(rec)
  defp revert(_did, {:info, rec}) when is_map(rec), do: ConcreteRuntime.InfoObjects.restore(rec)
  defp revert(_did, _), do: :ok

  defp drop_info(did) when is_binary(did), do: ConcreteRuntime.InfoObjects.drop(did)

  defp head_of(did) do
    cond do
      rec = ConcreteRuntime.DataObjects.record(did) ->
        {:ok, rec.cid}

      obj = ConcreteRuntime.InfoObjects.index_get(did) ->
        case ConcreteRuntime.InfoObjects.head_for_read(obj) do
          {:ok, cid, _} when is_binary(cid) -> {:ok, cid}
          {:error, reason} -> {:error, {:link_refused, did, reason}}
          _ -> {:error, {:link_refused, did, :not_found}}
        end

      true ->
        {:error, {:link_refused, did, :not_found}}
    end
  end
end
