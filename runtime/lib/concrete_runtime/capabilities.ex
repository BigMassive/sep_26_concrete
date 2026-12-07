defmodule ConcreteRuntime.Capabilities do
  @moduledoc """
  Capability objects on the chain (ADR 0015).

  A capability is a data object. Its payload names the holder, the verb, and
  the resource. `meaning` is a set of citations: the data-type commit that
  defines `Capability`, and the foundation and HQDM commits that block named.
  G is related to each capability so a restart that walks from G finds them.
  The check still matches holder, verb, and resource.

  `describes` is written once the data-type block names this object. It sits
  on the commit, beside `kind`.
  """

  def any_minted? do
    objects() != []
  end

  def projection(rec) when is_map(rec) do
    case object_view(rec) do
      [view] -> view
      _ -> nil
    end
  end

  def objects do
    ConcreteRuntime.DataObjects.all_dids()
    |> Enum.map(&ConcreteRuntime.DataObjects.record/1)
    |> Enum.flat_map(&object_view/1)
  end

  def for_holder(principal_id) when is_binary(principal_id) do
    Enum.filter(objects(), &(&1.holder == principal_id))
  end

  def publish(actor_id, cap) when is_binary(actor_id) and is_map(cap) do
    view = normalize(cap)
    ConcreteRuntime.Progress.note("Capability #{view.verb}")

    payload = %{
      "kind" => "capability",
      "holder" => view.holder,
      "verb" => view.verb,
      "resource" => view.resource,
      "workspace_cid" => view.workspace_cid,
      "alpha" => view.alpha,
      "beta" => view.beta,
      "omega" => view.omega,
      "meaning" => meaning_for(view)
    }

    with {:ok, rec} <- ConcreteRuntime.DataObjects.create(actor_id, "capability", payload, []),
         :ok <- hang(actor_id, rec.did, view.holder),
         :ok <- maybe_title(actor_id, rec.did, cap, view.holder) do
      {:ok, hd(object_view(rec))}
    end
  end

  def covers?(caps, principal_id, action, resource) when is_list(caps) do
    Enum.any?(caps, &covers_one?(&1, principal_id, action, resource))
  end

  defp covers_one?(cap, principal_id, action, _resource) when cap.verb == "any" do
    cap.holder == principal_id and is_binary(action)
  end

  defp covers_one?(cap, principal_id, action, resource) do
    cap.holder == principal_id and cap.verb == action and action != "mutate" and
      (cap.resource == "*" or cap.resource == resource)
  end

  defp hang(actor_id, did, holder) do
    case holder_d5(holder) do
      d5 when is_binary(d5) ->
        case ConcreteRuntime.WendyLinks.relate(actor_id, d5, did, everyone: false) do
          {:ok, _} -> :ok
          {:error, _} = err -> err
        end

      _ ->
        case circle_root(actor_id) do
          g when is_binary(g) ->
            ConcreteRuntime.WendyLinks.from_circle(actor_id, g, did)

          _ ->
            :ok
        end
    end
  end

  defp holder_d5(holder) when is_binary(holder) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    d5s = cot["d5"] || %{}
    d5 = d5s[holder]
    if is_binary(d5) and d5 != "", do: d5, else: nil
  end

  defp holder_d5(_), do: nil

  defp maybe_title(actor_id, cap_did, cap, holder) do
    title = cap[:title] || cap["title"]

    if is_binary(title) and title != "" do
      with {:ok, leaf} <-
             ConcreteRuntime.InfoObjects.create(actor_id, title,
               read_list: [holder],
               write_list: [actor_id]
             ),
           {:ok, _} <-
             ConcreteRuntime.WendyLinks.relate(actor_id, cap_did, leaf.did, everyone: false) do
        :ok
      end
    else
      :ok
    end
  end

  defp circle_root(actor_id) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}

    if is_binary(cot["g_did"]) and cot["g_did"] != "" do
      cot["g_did"]
    else
      Enum.find_value(ConcreteRuntime.InfoObjects.all_dids(), fn did ->
        case ConcreteRuntime.InfoObjects.get(actor_id, did) do
          {:ok, %{content: "Circle of Trust"}} -> did
          _ -> nil
        end
      end)
    end
  end

  defp meaning_for(%{meaning: citations}) when is_list(citations) and citations != [] do
    Enum.map(citations, &ConcreteRuntime.Commit.citation/1)
  end

  defp meaning_for(_cap) do
    objects()
    |> Enum.find_value(fn
      %{verb: "any", meaning: citations} when is_list(citations) -> citations
      _ -> nil
    end)
    |> List.wrap()
  end

  defp object_view(rec) when is_map(rec) do
    payload = Map.get(rec, :payload) || Map.get(rec, "payload")

    cond do
      is_map(payload) and payload["kind"] == "capability" ->
        [view(Map.get(rec, :did) || Map.get(rec, "did"), payload)]

      rec["kind"] == "capability" ->
        [view(rec["did"], rec)]

      true ->
        []
    end
  end

  defp object_view(_), do: []

  defp view(did, payload) do
    %{
      id: did,
      did: did,
      holder: payload["holder"],
      verb: payload["verb"],
      resource: payload["resource"] || "*",
      workspace_cid: payload["workspace_cid"],
      alpha: payload["alpha"] || 0,
      beta: payload["beta"] || 0,
      omega: payload["omega"] || 0,
      meaning: payload["meaning"] || []
    }
  end

  defp normalize(cap) do
    %{
      holder: cap[:holder] || cap["holder"],
      verb: cap[:verb] || cap["verb"],
      resource: cap[:resource] || cap["resource"] || "*",
      workspace_cid: cap[:workspace_cid] || cap["workspace_cid"],
      alpha: cap[:alpha] || cap["alpha"] || 0,
      beta: cap[:beta] || cap["beta"] || 0,
      omega: cap[:omega] || cap["omega"] || 0,
      meaning: cap[:meaning] || cap["meaning"]
    }
  end
end
