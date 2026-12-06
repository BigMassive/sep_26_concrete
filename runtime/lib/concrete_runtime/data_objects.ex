defmodule ConcreteRuntime.DataObjects do
  @moduledoc """
  Named **data**. The ContentHead is a `ConcreteCommit` with the same content
  blob as information: bytes, and a `describes` citation (ADR 0011). The
  foundation's first commit is the one new blob with no citation.
  There is no read tree and no write tree. Access is a capability. This slice
  still checks `read_holders` / `write_holders` on this index.

  Updating the payload writes a new commit whose parent is the previous
  head. A Wendy-link is not that write: `append_wendy/3` needs `write-info`
  and rewrites the links tree only. D4 payload has a tight read cap.
  Discovery sees markers only.
  """
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def list_markers(actor_id) when is_binary(actor_id) do
    GenServer.call(__MODULE__, {:list_markers, actor_id})
  end

  def get(actor_id, did) when is_binary(actor_id) and is_binary(did) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:get, actor_id, did})
  end

  def create(actor_id, label, payload, links \\ [], opts \\ []) do
    _ = {label, links}

    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"),
         :ok <- require_ipfs(),
         {:ok, draft} <-
           write_draft(
             payload,
             Keyword.get(opts, :read_holders, :members),
             Keyword.get(opts, :write_holders, :bootstrap),
             Keyword.get(opts, :describes)
           ),
         {:ok, named} <- attach_name(draft),
         :ok <- store_staged(named) do
      {:ok, public(named)}
    end
  end

  @doc false
  def stage_payload(actor_id, did, payload)
      when is_binary(actor_id) and is_binary(did) and is_map(payload) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"),
         rec when not is_nil(rec) <- record(did),
         :ok <- require_ipfs(),
         {:ok, draft} <- rewrite_draft(rec, payload, :keep) do
      {:ok, draft}
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def update(actor_id, did, payload, links, opts \\ []) do
    _ = links

    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"),
         rec when not is_nil(rec) <- record(did),
         :ok <- require_ipfs(),
         {:ok, draft} <-
           rewrite_draft(rec, payload, Keyword.get(opts, :describes, :keep)),
         {:ok, named} <- sync_head(draft),
         :ok <- store_staged(named) do
      {:ok, public(named)}
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def add_link(actor_id, from_did, to_did, _to_cid \\ nil) do
    everyone = early_data?(from_did) or early_data?(to_did)

    with {:ok, _} <-
           ConcreteRuntime.WendyLinks.relate(actor_id, from_did, to_did, everyone: everyone) do
      get(actor_id, from_did)
    end
  end

  def append_wendy(actor_id, did, entry) when is_map(entry) do
    with {:ok, %{record: rec}} <- stage_append_wendy(actor_id, did, entry),
         {:ok, named} <- sync_head(rec),
         :ok <- store_staged(named),
         {:ok, view} <- get(actor_id, named.did) do
      {:ok, view}
    end
  end

  @doc false
  def stage_append_wendy(actor_id, did, entry) when is_map(entry) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:stage_append, actor_id, did, entry})
  end

  @doc false
  def store_staged(record) when is_map(record) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:store_staged, record})
  end

  def user_list_payload(did) when is_binary(did) do
    case ConcreteRuntime.ServerCall.call(__MODULE__, {:user_list, did}) do
      {:ok, ids} = ok when is_list(ids) -> ok
      {:error, _} = err -> err
      _ -> {:error, :not_a_user_list}
    end
  end

  def d1_pubkeys do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}

    case user_list_payload(cot["d1_did"] || "") do
      {:ok, ids} -> ids
      _ -> []
    end
  end

  def records do
    case ConcreteRuntime.ServerCall.call(__MODULE__, :records) do
      list when is_list(list) -> list
      _ -> []
    end
  end

  def all_dids do
    case ConcreteRuntime.ServerCall.call(__MODULE__, :all_dids) do
      {:error, _} -> []
      dids -> dids
    end
  end

  def early_data?(did) when is_binary(did) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}

    indexed =
      did in [cot["d1_did"], cot["d2_did"], cot["d3_did"], cot["d4_did"]] or
        did in Map.values(cot["d5"] || %{})

    indexed or workspace_data?(did)
  end

  def early_data?(_), do: false

  def snapshot(did) when is_binary(did) do
    case ConcreteRuntime.ServerCall.call(__MODULE__, {:snapshot, did}) do
      {:error, _} -> nil
      rec -> rec
    end
  end

  def restore(nil), do: :ok

  def restore(record) when is_map(record) do
    _ = sync_head(record)
    ConcreteRuntime.ServerCall.call(__MODULE__, {:restore, record})
  end

  def drop(did) when is_binary(did) do
    case Process.whereis(__MODULE__) do
      nil -> :ok
      _ -> ConcreteRuntime.ServerCall.call(__MODULE__, {:drop, did})
    end
  end

  def reset do
    case Process.whereis(__MODULE__) do
      nil -> :ok
      _ -> GenServer.call(__MODULE__, :reset)
    end
  end

  def holders_for(did) when is_binary(did) do
    case Process.whereis(__MODULE__) do
      nil -> %{read: :members, write: :bootstrap}
      _ -> GenServer.call(__MODULE__, {:holders_for, did})
    end
  end

  def install(records) when is_list(records) do
    GenServer.call(__MODULE__, {:install, records})
  end

  def lookup_username(username) when is_binary(username) do
    GenServer.call(__MODULE__, {:lookup_username, username})
  end

  def member_d1(public_key) when is_binary(public_key) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:member_d1, public_key})
  end

  def check_pin(public_key, pin) when is_binary(public_key) and is_binary(pin) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:check_pin, public_key, pin})
  end

  def usernames do
    case ConcreteRuntime.ServerCall.call(__MODULE__, :usernames) do
      names when is_list(names) -> names
      _ -> []
    end
  end

  @doc """
  The `describes` citation on the commit `rec` names, or nil when that blob
  carries none. The commit is the record. A field cached on `rec` is used
  only when the blob cannot be read.
  """
  def commit_describes(rec) when is_map(rec) do
    cid = Map.get(rec, :cid) || Map.get(rec, "cid")

    cond do
      is_binary(cid) and cid != "" ->
        case ConcreteRuntime.Commit.load(ipfs(), cid) do
          {:ok, %{content: content}} -> ConcreteRuntime.Commit.describes(content)
          _ -> cached_describes(rec)
        end

      true ->
        cached_describes(rec)
    end
  end

  def record(did) when is_binary(did) do
    case ConcreteRuntime.ServerCall.call(__MODULE__, {:record, did}) do
      {:error, _} -> nil
      rec -> rec
    end
  end

  @impl true
  def init(opts) do
    data_dir = Keyword.fetch!(opts, :data_dir)
    path = Path.join(data_dir, "data_objects.json")
    holders = load_holders(Path.join(data_dir, "data_holders.json"))

    records =
      if chain_configured?() do
        []
      else
        load(path)
      end

    {:ok,
     %{
       path: path,
       holders_path: Path.join(data_dir, "data_holders.json"),
       holders: holders,
       records: records
     }}
  end

  @impl true
  def handle_call({:list_markers, actor_id}, _from, s) do
    case ConcreteRuntime.Bootstrap.authorize(actor_id, "discovery") do
      {:ok, _, _} ->
        {:reply, {:ok, Enum.map(s.records, &marker/1)}, s}

      {:error, _} = err ->
        {:reply, err, s}
    end
  end

  def handle_call({:get, actor_id, did}, _from, s) do
    case find_record(s.records, did) do
      nil ->
        {:reply, {:error, :not_found}, s}

      rec ->
        if payload_readable?(rec, actor_id, s.records) do
          {:reply, hydrate(rec), s}
        else
          {:reply, {:ok, marker(rec)}, s}
        end
    end
  end

  def handle_call({:create, actor_id, label, payload, links, opts}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"),
         :ok <- require_ipfs() do
      read_holders = Keyword.get(opts, :read_holders, :members)
      write_holders = Keyword.get(opts, :write_holders, :bootstrap)

      _ = {label, links}

      case write_new(actor_id, payload, read_holders, write_holders) do
        {:ok, rec} ->
          records = s.records ++ [rec]
          persist!(s.path, records)
          {:reply, {:ok, public(rec)}, %{s | records: records}}

        {:error, _} = err ->
          {:reply, err, s}
      end
    else
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:update, actor_id, did, payload, links}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"),
         rec when not is_nil(rec) <- find_record(s.records, did),
         :ok <- require_ipfs() do
      _ = links

      case rewrite(rec, payload) do
        {:ok, updated} ->
          records = replace(s.records, rec.did, updated)
          persist!(s.path, records)
          {:reply, {:ok, public(updated)}, %{s | records: records}}

        {:error, _} = err ->
          {:reply, err, s}
      end
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:stage_append, actor_id, did, entry}, _from, s) do
    with :ok <- require_link(actor_id),
         rec when not is_nil(rec) <- find_record(s.records, did),
         :ok <- require_ipfs() do
      entries = put_wendy(Map.get(rec, :entries, []), entry)

      case stage_links(rec, entries) do
        {:ok, staged} ->
          {:reply, {:ok, %{did: staged.did, head_cid: staged.cid, record: staged}}, s}

        {:error, _} = err ->
          {:reply, err, s}
      end
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:store_staged, record}, _from, s) do
    records =
      case find_record(s.records, record.did) do
        nil -> s.records ++ [record]
        _ -> replace(s.records, record.did, record)
      end

    persist!(s.path, records)
    {:reply, :ok, %{s | records: records}}
  end

  def handle_call({:append_wendy, actor_id, did, entry}, _from, s) do
    with :ok <- require_link(actor_id),
         rec when not is_nil(rec) <- find_record(s.records, did),
         :ok <- require_ipfs() do
      entries = put_wendy(Map.get(rec, :entries, []), entry)

      case advance_links(rec, entries) do
        {:ok, updated} ->
          records = replace(s.records, rec.did, updated)
          persist!(s.path, records)
          {:reply, {:ok, link_view(updated, actor_id, records)}, %{s | records: records}}

        {:error, _} = err ->
          {:reply, err, s}
      end
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:user_list, did}, _from, s) do
    reply =
      case find_record(s.records, did) do
        nil ->
          {:error, :not_found}

        rec ->
          case ConcreteRuntime.Commit.load(ipfs(), rec.cid) do
            {:ok, %{content: %{"payload" => payload}}} when is_map(payload) ->
              ids =
                payload["users"] ||
                  ConcreteRuntime.Directories.public_keys(s.records, %{payload: payload})

              if is_list(ids), do: {:ok, ids}, else: {:error, :not_a_user_list}

            _ ->
              {:error, :not_a_user_list}
          end
      end

    {:reply, reply, s}
  end

  def handle_call(:records, _from, s) do
    {:reply, s.records, s}
  end

  def handle_call(:all_dids, _from, s) do
    {:reply, Enum.map(s.records, & &1.did), s}
  end

  def handle_call({:snapshot, did}, _from, s) do
    {:reply, find_record(s.records, did), s}
  end

  def handle_call({:restore, record}, _from, s) do
    records =
      case find_record(s.records, record.did) do
        nil -> s.records ++ [record]
        _ -> replace(s.records, record.did, record)
      end

    persist!(s.path, records)
    {:reply, :ok, %{s | records: records}}
  end

  def handle_call({:drop, did}, _from, s) do
    records = Enum.reject(s.records, fn r -> r.did == did or iota_name(r) == did end)
    persist!(s.path, records)
    {:reply, :ok, %{s | records: records}}
  end

  def handle_call(:reset, _from, s) do
    persist!(s.path, [])
    {:reply, :ok, %{s | records: [], holders: %{}}}
  end

  def handle_call({:holders_for, did}, _from, s) do
    reply =
      case find_record(s.records, did) do
        nil ->
          Map.get(s.holders, did, %{read: :members, write: :bootstrap})

        rec ->
          %{read: rec.read_holders, write: Map.get(rec, :write_holders, :bootstrap)}
      end

    {:reply, reply, s}
  end

  def handle_call({:install, records}, _from, s) do
    records =
      Enum.map(records, fn rec ->
        case Map.get(s.holders, rec.did) do
          nil -> rec
          h -> %{rec | read_holders: h.read, write_holders: h.write}
        end
      end)

    persist!(s.path, records)
    {:reply, :ok, %{s | records: records}}
  end

  def handle_call({:lookup_username, username}, _from, s) do
    d3 = cot_record(s.records, "d3_did")

    pairs = (d3 && ConcreteRuntime.Directories.username_pairs(s.records, d3)) || []

    reply =
      case Enum.find(pairs, fn p ->
             (p["username"] || p[:username]) == username
           end) do
        nil ->
          {:error, :unknown_username}

        pair ->
          {:ok,
           %{
             public_key: pair["public_key"] || pair[:public_key],
             username: pair["username"] || pair[:username]
           }}
      end

    {:reply, reply, s}
  end

  def handle_call({:member_d1, public_key}, _from, s) do
    d1 = cot_record(s.records, "d1_did")
    keys = (d1 && ConcreteRuntime.Directories.public_keys(s.records, d1)) || []

    reply = if public_key in keys, do: :ok, else: {:error, :not_on_d1}
    {:reply, reply, s}
  end

  def handle_call({:check_pin, public_key, pin}, _from, s) do
    d4 = cot_record(s.records, "d4_did")

    pairs = (d4 && ConcreteRuntime.Directories.pin_pairs(s.records, d4)) || []

    reply =
      case Enum.find(pairs, fn p -> (p["public_key"] || p[:public_key]) == public_key end) do
        nil ->
          {:error, :pin_mismatch}

        pair ->
          stored = to_string(pair["pin"] || pair[:pin] || "")
          if stored == pin, do: :ok, else: {:error, :pin_mismatch}
      end

    {:reply, reply, s}
  end

  def handle_call(:usernames, _from, s) do
    d3 = cot_record(s.records, "d3_did")

    names =
      (d3 &&
         Enum.map(ConcreteRuntime.Directories.username_pairs(s.records, d3), fn p ->
           %{
             username: p["username"] || p[:username],
             public_key: p["public_key"] || p[:public_key]
           }
         end)) || []

    {:reply, names, s}
  end

  def handle_call({:record, did}, _from, s) do
    {:reply, find_record(s.records, did), s}
  end

  defp write_new(_actor_id, payload, read_holders, write_holders) do
    payload = stringify_keys(payload)

    rec0 = %{
      kind: "data",
      payload: payload,
      entries: [],
      links: [],
      read_holders: read_holders,
      write_holders: write_holders
    }

    with {:ok, cid} <-
           ConcreteRuntime.Commit.write(ipfs(),
             content: ConcreteRuntime.Commit.data_content(payload),
             links: [],
             parent: nil
           ),
         {:ok, rec} <- attach_name(Map.put(rec0, :cid, cid)) do
      {:ok, rec}
    end
  end

  defp write_draft(payload, read_holders, write_holders, describes) do
    payload = stringify_keys(payload)

    rec0 = %{
      kind: "data",
      payload: payload,
      entries: [],
      links: [],
      read_holders: read_holders,
      write_holders: write_holders
    }

    blob = content_blob(payload, describes)

    with {:ok, cid} <-
           ConcreteRuntime.Commit.write(ipfs(),
             content: blob,
             links: [],
             parent: nil
           ) do
      {:ok, Map.merge(rec0, %{cid: cid, describes: ConcreteRuntime.Commit.describes(blob)})}
    end
  end

  defp rewrite_draft(rec, payload, describes) do
    payload = stringify_keys(payload)
    describes = resolve_describes(rec, describes)

    with {:ok, cid} <-
           ConcreteRuntime.Commit.advance(ipfs(), rec.cid,
             content: content_blob(payload, describes)
           ) do
      {:ok, %{rec | cid: cid, payload: payload, describes: describes}}
    end
  end

  defp content_blob(payload, nil), do: ConcreteRuntime.Commit.data_content(payload)

  defp content_blob(payload, describes),
    do: ConcreteRuntime.Commit.data_content(payload, describes: describes)

  defp rewrite(rec, payload) do
    payload = stringify_keys(payload)
    describes = resolve_describes(rec, :keep)

    with {:ok, cid} <-
           ConcreteRuntime.Commit.advance(ipfs(), rec.cid,
             content: content_blob(payload, describes)
           ),
         {:ok, named} <- sync_head(%{rec | cid: cid, payload: payload, describes: describes}) do
      {:ok, named}
    end
  end

  defp resolve_describes(rec, :keep), do: commit_describes(rec)
  defp resolve_describes(_rec, describes), do: describes

  defp advance_links(rec, entries) do
    with {:ok, staged} <- stage_links(rec, entries),
         {:ok, named} <- sync_head(staged) do
      {:ok, named}
    end
  end

  defp stage_links(rec, entries) do
    with {:ok, cid} <- ConcreteRuntime.Commit.advance(ipfs(), rec.cid, links: entries) do
      {:ok,
       %{
         rec
         | cid: cid,
           entries: entries,
           links: ConcreteRuntime.Commit.project_links(entries, rec.did)
       }}
    end
  end

  defp put_wendy(entries, %{wendy: wendy} = entry) do
    if Enum.any?(entries, &(&1.wendy == wendy)) do
      Enum.map(entries, fn existing -> if existing.wendy == wendy, do: entry, else: existing end)
    else
      entries ++ [entry]
    end
  end

  defp attach_name(rec) do
    mod = identity_mod()

    if mod.configured?() do
      case mod.create_and_publish(head_cid: rec.cid) do
        {:ok, created} ->
          did = created.did

          with :ok <- mod.require_on_chain_head(did, rec.cid) do
            {:ok,
             Map.merge(rec, %{
               did: did,
               iota_did: did,
               identity_object_id: created.identity_object_id,
               controller_cap_id: Map.get(created, :controller_cap_id)
             })}
          end

        {:error, reason} ->
          {:error, {:iota_identity_create_failed, reason}}
      end
    else
      {:ok,
       Map.merge(rec, %{
         did: "did:concrete:lab:data:#{short_id()}",
         iota_did: nil
       })}
    end
  end

  defp sync_head(rec) do
    mod = identity_mod()

    case iota_name(rec) do
      did when is_binary(did) and did != "" ->
        if mod.configured?() do
          case move_head(mod, did, rec.cid, rec) do
            {:ok, resolved} ->
              with :ok <- ConcreteRuntime.IotaIdentity.match_on_chain_head(resolved, rec.cid) do
                {:ok, rec}
              end

            {:error, reason} ->
              {:error, {:iota_identity_update_failed, reason}}
          end
        else
          {:ok, rec}
        end

      _ ->
        {:ok, rec}
    end
  end

  defp hydrate(rec) do
    with {:ok, cid, source} <- cid_for_read(rec),
         {:ok, loaded} <- ConcreteRuntime.Commit.load(ipfs(), cid) do
      payload = loaded.content["payload"] || rec.payload

      {:ok,
       public(rec)
       |> Map.put(:cid, cid)
       |> Map.put(:cid_source, source)
       |> Map.put(:payload, payload)
       |> Map.put(:describes, ConcreteRuntime.Commit.describes(loaded.content))
       |> Map.put(:links, ConcreteRuntime.Commit.project_links(loaded.links, rec.did))}
    end
  end

  defp cid_for_read(rec) do
    case iota_name(rec) do
      did when is_binary(did) and did != "" ->
        case identity_mod().resolve(did) do
          {:ok, resolved} ->
            case ConcreteRuntime.IotaIdentity.on_chain_head_cid(resolved) do
              {:ok, cid} -> {:ok, cid, "on_chain"}
              {:error, _} = err -> err
            end

          {:error, reason} ->
            {:error, {:iota_resolve_failed, reason}}
        end

      _ ->
        {:ok, rec.cid, "otp_index"}
    end
  end

  defp payload_readable?(rec, actor_id, records) do
    case rec.read_holders do
      :bootstrap ->
        bootstrap?(actor_id)

      :members ->
        bootstrap?(actor_id) or d1_member?(records, actor_id)

      list when is_list(list) ->
        actor_id in list

      _ ->
        false
    end
  end

  def write_permitted?(actor_id, rec) when is_binary(actor_id) and is_map(rec) do
    require_write(rec, actor_id) == :ok
  end

  @doc """
  Whether this principal may store a Wendy-link on the data name.
  `write-info` covers it. Payload-write holders are not consulted.
  """
  def link_permitted?(actor_id, rec) when is_binary(actor_id) and is_map(rec) do
    require_link(actor_id)
  end

  defp require_link(actor_id) do
    case ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info") do
      {:ok, _, _} -> :ok
      _ -> {:error, :capability_denied}
    end
  end

  defp link_view(rec, actor_id, records) do
    if payload_readable?(rec, actor_id, records) do
      public(rec)
    else
      marker(rec)
    end
  end

  defp require_write(rec, actor_id) do
    cond do
      bootstrap?(actor_id) ->
        :ok

      rec.write_holders == :bootstrap ->
        {:error, :capability_denied}

      is_list(rec.write_holders) and actor_id in rec.write_holders ->
        :ok

      d5_owner?(rec, actor_id) ->
        :ok

      true ->
        {:error, :capability_denied}
    end
  end

  defp bootstrap?(actor_id) do
    match?({:ok, _, _}, ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"))
  end

  defp workspace_data?(did) do
    case record(did) do
      %{payload: payload} when is_map(payload) ->
        Map.has_key?(payload, "workspace_id") or Map.has_key?(payload, :workspace_id)

      _ ->
        false
    end
  end

  defp d1_member?(records, actor_id) do
    d1 = cot_record(records, "d1_did")
    keys = (d1 && ConcreteRuntime.Directories.public_keys(records, d1)) || []
    actor_id in keys
  end

  defp marker(rec) do
    %{
      did: rec.did,
      kind: "data",
      marker: true,
      links: encode_links(rec.links)
    }
  end

  defp public(rec) do
    %{
      did: rec.did,
      iota_did: iota_name(rec),
      cid: rec.cid,
      kind: "data",
      payload: rec.payload,
      links: encode_links(rec.links),
      read_holders: rec.read_holders,
      write_holders: Map.get(rec, :write_holders, :bootstrap),
      identity_object_id: Map.get(rec, :identity_object_id),
      controller_cap_id: Map.get(rec, :controller_cap_id),
      describes: cached_describes(rec)
    }
  end

  defp cached_describes(rec) do
    case Map.get(rec, :describes) || Map.get(rec, "describes") do
      %{"did" => did, "cid" => cid} = citation
      when is_binary(did) and did != "" and is_binary(cid) and cid != "" ->
        citation

      _ ->
        nil
    end
  end

  defp encode_links(nil), do: []

  defp encode_links(list) when is_list(list) do
    Enum.map(list, fn
      %{did: did} = l -> %{did: did, cid: Map.get(l, :cid)}
      %{"did" => did} = l -> %{did: did, cid: l["cid"]}
      did when is_binary(did) -> %{did: did, cid: nil}
    end)
  end

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_val(v)}
      {k, v} -> {k, stringify_val(v)}
    end)
  end

  defp stringify_keys(other), do: other

  defp stringify_val(list) when is_list(list), do: Enum.map(list, &stringify_val/1)
  defp stringify_val(map) when is_map(map), do: stringify_keys(map)
  defp stringify_val(other), do: other

  defp cot_record(records, key) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    did = cot[key]
    if is_binary(did), do: find_record(records, did), else: nil
  end

  defp d5_owner?(rec, actor_id) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    d5s = Map.values(cot["d5"] || %{})
    key = rec.payload["public_key"] || rec.payload[:public_key]
    rec.did in d5s and key == actor_id
  end

  defp find_record(records, did) do
    Enum.find(records, fn r -> r.did == did or iota_name(r) == did end)
  end

  defp replace(records, did, updated) do
    Enum.map(records, fn r -> if r.did == did or iota_name(r) == did, do: updated, else: r end)
  end

  defp iota_name(rec) do
    case Map.get(rec, :iota_did) do
      did when is_binary(did) and did != "" ->
        did

      _ ->
        did = Map.get(rec, :did)
        if is_binary(did) and String.starts_with?(did, "did:iota:"), do: did, else: nil
    end
  end

  defp require_ipfs do
    case ipfs().ping() do
      :ok -> :ok
      {:error, reason} -> {:error, {:ipfs_unavailable, reason}}
    end
  end

  defp move_head(mod, did, cid, rec) do
    meta = %{
      "controller_cap_id" => Map.get(rec, :controller_cap_id),
      "identity_object_id" => Map.get(rec, :identity_object_id)
    }

    if function_exported?(mod, :update_head, 3) do
      mod.update_head(did, cid, meta)
    else
      mod.update_head(did, cid)
    end
  end

  defp identity_mod do
    Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)
  end

  defp ipfs do
    Application.get_env(:concrete_runtime, :ipfs, ConcreteRuntime.IPFS)
  end

  defp load(path) do
    if File.exists?(path) do
      path
      |> File.read!()
      |> Jason.decode!()
      |> Enum.map(&from_json/1)
    else
      []
    end
  end

  defp persist!(path, records) do
    if chain_configured?() do
      File.rm(path)
      write_holders(Path.join(Path.dirname(path), "data_holders.json"), records)
    else
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, Jason.encode!(Enum.map(records, &to_json/1), pretty: true))
    end
  end

  defp chain_configured? do
    mod = Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)
    function_exported?(mod, :configured?, 0) and mod.configured?()
  end

  defp load_holders(path) do
    case File.read(path) do
      {:ok, body} ->
        case Jason.decode(body) do
          {:ok, map} when is_map(map) ->
            Map.new(map, fn {did, h} ->
              {did, %{read: decode_holders(h["read"]), write: decode_holders(h["write"])}}
            end)

          _ ->
            %{}
        end

      _ ->
        %{}
    end
  end

  defp write_holders(path, records) do
    File.mkdir_p!(Path.dirname(path))

    map =
      Map.new(records, fn r ->
        {r.did,
         %{
           "read" => encode_holders(r.read_holders),
           "write" => encode_holders(Map.get(r, :write_holders, :bootstrap))
         }}
      end)

    File.write!(path, Jason.encode!(map, pretty: true))
  end

  defp to_json(r) do
    %{
      "did" => r.did,
      "iota_did" => iota_name(r),
      "cid" => r.cid,
      "kind" => "data",
      "payload" => stringify_keys(r.payload),
      "entries" => dump_entries(Map.get(r, :entries, [])),
      "links" => Enum.map(encode_links(r.links), fn l -> %{"did" => l.did, "cid" => l.cid} end),
      "read_holders" => encode_holders(r.read_holders),
      "write_holders" => encode_holders(Map.get(r, :write_holders, :bootstrap)),
      "identity_object_id" => Map.get(r, :identity_object_id),
      "controller_cap_id" => Map.get(r, :controller_cap_id)
    }
  end

  defp from_json(m) do
    %{
      did: m["did"],
      iota_did: m["iota_did"],
      cid: m["cid"],
      kind: "data",
      payload: m["payload"] || %{},
      entries: load_entries(m["entries"] || []),
      links: encode_links(m["links"] || []),
      read_holders: decode_holders(m["read_holders"]),
      write_holders: decode_holders(m["write_holders"] || "bootstrap"),
      identity_object_id: m["identity_object_id"],
      controller_cap_id: m["controller_cap_id"]
    }
  end

  defp dump_entries(entries) do
    Enum.map(entries, fn entry ->
      %{
        "wendy" => entry.wendy,
        "ends" =>
          Enum.map(entry.ends, fn ending -> %{"did" => ending.did, "cid" => ending.cid} end)
      }
    end)
  end

  defp load_entries(entries) do
    Enum.map(entries, fn entry ->
      %{
        wendy: entry["wendy"],
        ends:
          Enum.map(entry["ends"] || [], fn ending -> %{did: ending["did"], cid: ending["cid"]} end)
      }
    end)
  end

  defp encode_holders(:bootstrap), do: "bootstrap"
  defp encode_holders(:members), do: "members"
  defp encode_holders(list) when is_list(list), do: list
  defp encode_holders(_), do: "members"

  defp decode_holders("bootstrap"), do: :bootstrap
  defp decode_holders("members"), do: :members
  defp decode_holders(list) when is_list(list), do: list
  defp decode_holders(_), do: :members

  defp short_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end
end
