defmodule ConcreteRuntime.Directories do
  @moduledoc """
  D1–D5 as sets of individuals (ADR 0014, ADR 0015).

  D1 holds memberships, D2 nodes, D3 display names, D4 PINs. Each discovery
  root cites its person. The public key lives on one PublicKey sign. A set
  payload lists member DIDs. Callers that still need a pubkey or a pair ask
  here, and the walk uses the records already in hand so a server call does
  not re-enter itself.
  """

  def empty_set(class) when is_binary(class) do
    %{"kind" => "set", "class" => class, "members" => []}
  end

  def enrol_founder(actor_id, ctx) when is_binary(actor_id) and is_map(ctx) do
    describes = ctx.describes

    with {:ok, person} <- individual(actor_id, "Person", %{}, describes),
         {:ok, key} <-
           individual(
             actor_id,
             "PublicKey",
             %{"person" => person.did, "public_key" => ctx.public_key},
             describes
           ),
         {:ok, name} <-
           individual(
             actor_id,
             "DisplayName",
             %{"person" => person.did, "username" => ctx.username},
             describes
           ),
         {:ok, pin} <-
           individual(
             actor_id,
             "Pin",
             %{"person" => person.did, "pin" => ctx.pin},
             describes
           ),
         {:ok, ek} <-
           individual(actor_id, "EndorsementKey", %{"public_key" => ctx.ek}, describes),
         {:ok, node} <-
           individual(actor_id, "Node", %{"endorsement_key" => ek.did}, describes),
         {:ok, membership} <-
           individual(actor_id, "Membership", %{"person" => person.did}, describes),
         :ok <- relate(actor_id, person.did, key.did),
         :ok <- relate(actor_id, person.did, name.did),
         :ok <- add_member(actor_id, ctx.d1, membership.did),
         :ok <- add_member(actor_id, ctx.d2, node.did),
         :ok <- add_member(actor_id, ctx.d3, name.did),
         :ok <- add_member(actor_id, ctx.d4, pin.did),
         :ok <-
           put_root(actor_id, ctx.d5, person.did, ctx.public_key, ctx.username, describes) do
      {:ok, %{person: person.did}}
    end
  end

  def ensure_member(actor_id, set_did, class, fields) when is_binary(set_did) do
    describes = type_citation()

    with {:ok, made} <- individual(actor_id, class, fields, describes),
         :ok <- add_member(actor_id, set_did, made.did) do
      {:ok, made}
    end
  end

  def person_for_key(public_key) when is_binary(public_key) do
    Enum.find_value(ConcreteRuntime.DataObjects.all_dids(), fn did ->
      case ConcreteRuntime.DataObjects.record(did) do
        %{payload: %{"class" => "PublicKey", "public_key" => ^public_key, "person" => person}} =
            rec ->
          if cited_class?(rec, "PublicKey"), do: person, else: nil

        _ ->
          nil
      end
    end)
  end

  def public_keys(records, %{payload: payload}) when is_list(records) do
    cond do
      is_list(payload["pubkeys"]) ->
        payload["pubkeys"]

      is_list(payload["members"]) ->
        payload["members"]
        |> Enum.map(&find(records, &1))
        |> Enum.map(&key_of(records, &1))
        |> Enum.reject(&is_nil/1)

      true ->
        []
    end
  end

  def public_keys(set) when is_map(set) do
    public_keys(ConcreteRuntime.DataObjects.records(), set)
  end

  def endorsement_keys(records, %{payload: payload}) when is_list(records) do
    cond do
      is_list(payload["eks"]) ->
        payload["eks"]

      is_list(payload["members"]) ->
        payload["members"]
        |> Enum.map(&find(records, &1))
        |> Enum.map(&ek_of(records, &1))
        |> Enum.reject(&is_nil/1)

      true ->
        []
    end
  end

  def endorsement_keys(set) when is_map(set),
    do: endorsement_keys(ConcreteRuntime.DataObjects.records(), set)

  def username_pairs(records, %{payload: payload}) when is_list(records) do
    cond do
      is_list(payload["members"]) and payload["class"] == "DisplayName" ->
        Enum.map(payload["members"], fn did ->
          rec = find(records, did)
          p = rec && rec.payload

          %{
            "public_key" => p && key_of(records, %{payload: %{"person" => p["person"]}}),
            "username" => p && p["username"]
          }
        end)

      is_list(payload["pairs"]) ->
        payload["pairs"]

      true ->
        []
    end
  end

  def username_pairs(set) when is_map(set),
    do: username_pairs(ConcreteRuntime.DataObjects.records(), set)

  def pin_pairs(records, %{payload: payload}) when is_list(records) do
    cond do
      is_list(payload["pairs"]) and payload["class"] == "Pin" ->
        payload["pairs"]

      is_list(payload["members"]) and payload["class"] == "Pin" ->
        Enum.map(payload["members"], fn did ->
          rec = find(records, did)
          p = rec && rec.payload

          %{
            "public_key" => p && key_of(records, %{payload: %{"person" => p["person"]}}),
            "pin" => p && p["pin"]
          }
        end)

      is_list(payload["pairs"]) ->
        payload["pairs"]

      true ->
        []
    end
  end

  def pin_pairs(set) when is_map(set), do: pin_pairs(ConcreteRuntime.DataObjects.records(), set)

  defp individual(actor_id, class, fields, describes) do
    ConcreteRuntime.Progress.note(class)

    payload =
      fields
      |> Map.new(fn {k, v} -> {to_string(k), v} end)
      |> Map.put("kind", "individual")
      |> Map.put("class", class)

    opts = if describes, do: [describes: describes], else: []
    ConcreteRuntime.DataObjects.create(actor_id, class, payload, [], opts)
  end

  defp add_member(actor_id, set_did, member_did) do
    rec = ConcreteRuntime.DataObjects.record(set_did)
    members = rec.payload["members"] || []
    payload = Map.put(rec.payload, "members", Enum.uniq(members ++ [member_did]))

    with {:ok, _} <- ConcreteRuntime.DataObjects.update(actor_id, set_did, payload, rec.links),
         :ok <- relate(actor_id, set_did, member_did) do
      :ok
    end
  end

  defp put_root(actor_id, d5_did, person_did, public_key, username, describes) do
    rec = ConcreteRuntime.DataObjects.record(d5_did)

    payload = %{
      "kind" => "individual",
      "class" => "DiscoveryRoot",
      "person" => person_did,
      "public_key" => public_key,
      "username" => username
    }

    with {:ok, _} <-
           ConcreteRuntime.DataObjects.update(actor_id, d5_did, payload, rec.links,
             describes: describes
           ),
         :ok <- relate(actor_id, d5_did, person_did) do
      :ok
    end
  end

  defp relate(actor_id, left, right) do
    case ConcreteRuntime.WendyLinks.relate(actor_id, left, right, everyone: true) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp type_citation do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    did = cot["data_types_did"]
    rec = is_binary(did) && ConcreteRuntime.DataObjects.record(did)
    if rec, do: %{"did" => did, "cid" => rec.cid}, else: nil
  end

  defp key_of(_records, nil), do: nil

  defp key_of(_records, %{payload: %{"class" => "PublicKey", "public_key" => key}} = rec) do
    if cited_class?(rec, "PublicKey"), do: key, else: nil
  end

  defp key_of(records, %{payload: %{"class" => "Membership", "person" => person}}) do
    key_of(records, find(records, person))
  end

  defp key_of(records, %{payload: %{"person" => person}}) when is_binary(person) do
    key_of_person(records, person)
  end

  defp key_of(records, %{did: did, payload: %{"class" => "Person"}}) do
    key_of_person(records, did)
  end

  defp key_of(_records, %{payload: %{"public_key" => key}}) when is_binary(key), do: key
  defp key_of(_, _), do: nil

  defp cited_class?(rec, class) do
    case ConcreteRuntime.DataObjects.commit_describes(rec) do
      nil -> true
      citation -> ConcreteRuntime.DataTypes.defines_citation?(citation, class)
    end
  end

  defp key_of_person(records, person_did) do
    Enum.find_value(records, fn rec ->
      payload = rec.payload || %{}

      if payload["class"] == "PublicKey" and payload["person"] == person_did do
        payload["public_key"]
      end
    end)
  end

  defp ek_of(records, %{payload: %{"class" => "Node", "endorsement_key" => ek_did}}) do
    case find(records, ek_did) do
      %{payload: %{"public_key" => key}} -> key
      _ -> nil
    end
  end

  defp ek_of(_, _), do: nil

  defp find(records, did) do
    Enum.find(records, fn rec -> rec.did == did end)
  end
end
