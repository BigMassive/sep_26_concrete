defmodule ConcreteRuntime.InfoObjects do
  @moduledoc """
  Named info objects, gated by bootstrap capability.

  Stages A–D (ADR 0007): Identity configured ⇒ fail-closed mutate, GET from
  ContentHead, API `did` is `did:iota:…`, and OTP persists an index
  (iota DID, ControllerCap id) with no authoritative head.
  The head is a ConcreteCommit: content, links, read, and write trees (ADR 0011).
  There is no commit message and no author on the commit.
  Without a package, keep the Phase 1 lab DID path (`did:concrete:lab:<id>`).
  Leftover lab-DID objects remain addressable.
  """
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def list(actor_id) when is_binary(actor_id) do
    GenServer.call(__MODULE__, {:list, actor_id})
  end

  def get(actor_id, did) when is_binary(actor_id) and is_binary(did) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:get, actor_id, did})
  end

  def snapshot(did) when is_binary(did) do
    case ConcreteRuntime.ServerCall.call(__MODULE__, {:snapshot, did}) do
      {:error, _} -> nil
      obj -> obj
    end
  end

  def restore(nil), do: :ok

  def restore(record) when is_map(record) do
    # Chain rollback stays outside this server. The call only writes the index.
    _ = sync_iota_head(record)
    ConcreteRuntime.ServerCall.call(__MODULE__, {:restore, record})
  end

  def drop(did) when is_binary(did) do
    case Process.whereis(__MODULE__) do
      nil -> :ok
      _ -> ConcreteRuntime.ServerCall.call(__MODULE__, {:drop, did})
    end
  end

  def create(principal_id, content, opts \\ []) do
    # Identity publish stays outside the server. The server only stores the index.
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         :ok <- ConcreteRuntime.Vault.require_usable(principal_id),
         :ok <- require_ipfs(),
         {:ok, checkpoint} <- optional_iota_checkpoint(),
         {:ok, draft} <- build_new(principal_id, content, opts, checkpoint),
         {:ok, named} <- attach_iota_identity(draft),
         :ok <- store_staged(named),
         {:ok, public} <- hydrate(named) do
      {:ok, public}
    end
  end

  def advance(principal_id, did, content, opts \\ []) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         :ok <- ConcreteRuntime.Vault.require_usable(principal_id),
         :ok <- require_ipfs(),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_write(obj, principal_id),
         {:ok, checkpoint} <- optional_iota_checkpoint(),
         {:ok, updated} <- build_advance(obj, principal_id, content, opts, checkpoint),
         {:ok, named} <- sync_iota_head(updated),
         :ok <- store_staged(named),
         {:ok, public} <- hydrate(named) do
      {:ok, public}
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def add_link(principal_id, did, to_did, _to_cid \\ nil) do
    everyone =
      ConcreteRuntime.DataObjects.early_data?(did) or
        ConcreteRuntime.DataObjects.early_data?(to_did)

    case ConcreteRuntime.WendyLinks.relate(principal_id, did, to_did, everyone: everyone) do
      {:ok, _} -> :ok
      other -> other
    end
  end

  def append_wendy(actor_id, did, entry) when is_map(entry) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info"),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_link_write(obj, actor_id),
         :ok <- require_ipfs(),
         {:ok, staged} <- stage_links(obj, put_wendy(Map.get(obj, :entries, []), entry)),
         {:ok, named} <- sync_iota_head(staged),
         :ok <- store_staged(named) do
      :ok
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def replace_links(actor_id, did, entries) when is_list(entries) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info"),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_write(obj, actor_id),
         :ok <- require_ipfs(),
         {:ok, staged} <- stage_links(obj, entries),
         {:ok, named} <- sync_iota_head(staged),
         :ok <- store_staged(named) do
      :ok
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  @doc false
  def stage_replace_links(actor_id, did, entries) when is_list(entries) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info"),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_write(obj, actor_id),
         :ok <- require_ipfs(),
         {:ok, staged} <- stage_links(obj, entries) do
      {:ok, plan(staged)}
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  @doc false
  def stage_append_wendy(actor_id, did, entry) when is_map(entry) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info"),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_link_write(obj, actor_id),
         :ok <- require_ipfs(),
         {:ok, staged} <- stage_links(obj, put_wendy(Map.get(obj, :entries, []), entry)) do
      {:ok, plan(staged)}
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  @doc false
  def store_staged(record) when is_map(record) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:store_staged, record})
  end

  def add_reader(principal_id, did, public_key) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- index_get(did),
         :ok <- require_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, staged} <-
           stage_read(obj, put_principal(Map.get(obj, :read_entries, []), public_key)),
         {:ok, named} <- sync_iota_head(staged),
         :ok <- store_staged(named) do
      :ok
    else
      nil -> {:error, :not_found}
      {:error, _} = err -> err
    end
  end

  def index_get(did) when is_binary(did) do
    ConcreteRuntime.ServerCall.call(__MODULE__, {:index_get, did})
  end

  def all_dids do
    case ConcreteRuntime.ServerCall.call(__MODULE__, :all_dids) do
      {:error, _} -> []
      dids -> dids
    end
  end

  def link_permitted?(obj, actor_id) when is_map(obj) and is_binary(actor_id) do
    require_link_write(obj, actor_id)
  end

  def reset do
    case Process.whereis(__MODULE__) do
      nil -> :ok
      _ -> GenServer.call(__MODULE__, :reset)
    end
  end

  def install(objects) when is_list(objects) do
    GenServer.call(__MODULE__, {:install, objects})
  end

  @impl true
  def init(opts) do
    data_dir = Keyword.fetch!(opts, :data_dir)
    path = Path.join(data_dir, "info_objects.json")
    state = if chain_configured?(), do: [], else: load(path)
    {:ok, %{path: path, objects: state}}
  end

  @impl true
  def handle_call({:list, actor_id}, _from, s) do
    objects =
      s.objects
      |> Enum.filter(&readable?(&1, actor_id))
      |> Enum.map(&public/1)

    {:reply, objects, s}
  end

  def handle_call({:get, actor_id, did}, _from, s) do
    case find_object(s.objects, did) do
      nil ->
        {:reply, {:error, :not_found}, s}

      obj ->
        if readable?(obj, actor_id) do
          case hydrate(obj) do
            {:ok, public} -> {:reply, {:ok, public}, s}
            err -> {:reply, err, s}
          end
        else
          {:reply, {:error, :not_found}, s}
        end
    end
  end

  def handle_call({:snapshot, did}, _from, s) do
    {:reply, find_object(s.objects, did), s}
  end

  def handle_call({:restore, record}, _from, s) do
    objects =
      case find_object(s.objects, record.did) do
        nil -> s.objects ++ [record]
        _ -> replace_obj(s.objects, record, record)
      end

    persist!(s.path, objects)
    {:reply, :ok, %{s | objects: objects}}
  end

  def handle_call({:drop, did}, _from, s) do
    objects = Enum.reject(s.objects, fn o -> o.did == did or Map.get(o, :iota_did) == did end)
    persist!(s.path, objects)
    {:reply, :ok, %{s | objects: objects}}
  end

  def handle_call({:index_get, did}, _from, s) do
    {:reply, find_object(s.objects, did), s}
  end

  def handle_call(:all_dids, _from, s) do
    {:reply, Enum.map(s.objects, & &1.did), s}
  end

  def handle_call(:reset, _from, s) do
    persist!(s.path, [])
    {:reply, :ok, %{s | objects: []}}
  end

  def handle_call({:install, objects}, _from, s) do
    persist!(s.path, objects)
    {:reply, :ok, %{s | objects: objects}}
  end

  def handle_call({:append_wendy, principal_id, did, entry}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_link_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, updated} <-
           advance_links(obj, put_wendy(Map.get(obj, :entries, []), entry)) do
      objects = replace_obj(s.objects, obj, updated)
      persist!(s.path, objects)
      {:reply, :ok, %{s | objects: objects}}
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:stage_replace, principal_id, did, entries}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, staged} <- stage_links(obj, entries) do
      {:reply, {:ok, plan(staged)}, s}
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:stage_append, principal_id, did, entry}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_link_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, staged} <-
           stage_links(obj, put_wendy(Map.get(obj, :entries, []), entry)) do
      {:reply, {:ok, plan(staged)}, s}
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:store_staged, record}, _from, s) do
    stored = index_record(record)

    objects =
      case find_object(s.objects, stored.did) do
        nil -> s.objects ++ [stored]
        old -> replace_obj(s.objects, old, stored)
      end

    persist!(s.path, objects)
    {:reply, :ok, %{s | objects: objects}}
  end

  def handle_call({:replace_links, principal_id, did, entries}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, updated} <- advance_links(obj, entries) do
      objects = replace_obj(s.objects, obj, updated)
      persist!(s.path, objects)
      {:reply, :ok, %{s | objects: objects}}
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:add_reader, principal_id, did, public_key}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_write(obj, principal_id),
         :ok <- require_ipfs(),
         {:ok, updated} <-
           advance_read(obj, put_principal(Map.get(obj, :read_entries, []), public_key)) do
      objects = replace_obj(s.objects, obj, updated)
      persist!(s.path, objects)
      {:reply, :ok, %{s | objects: objects}}
    else
      nil -> {:reply, {:error, :not_found}, s}
      {:error, _} = err -> {:reply, err, s}
    end
  end

  def handle_call({:create, principal_id, content, opts}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         :ok <- ConcreteRuntime.Vault.require_usable(principal_id),
         :ok <- require_ipfs(),
         {:ok, checkpoint} <- optional_iota_checkpoint(),
         {:ok, obj} <- build_new(principal_id, content, opts, checkpoint),
         {:ok, obj} <- attach_iota_identity(obj) do
      obj = index_record(obj)
      objects = s.objects ++ [obj]
      persist!(s.path, objects)
      state = %{s | objects: objects}

      case hydrate(obj) do
        {:ok, public} -> {:reply, {:ok, public}, state}
        {:error, _} = err -> {:reply, err, state}
      end
    else
      {:error, :capability_denied} = err ->
        {:reply, err, s}

      {:error, _} = err ->
        {:reply, err, s}
    end
  end

  def handle_call({:advance, principal_id, did, content, opts}, _from, s) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(principal_id, "write-info"),
         :ok <- ConcreteRuntime.Vault.require_usable(principal_id),
         :ok <- require_ipfs(),
         obj when not is_nil(obj) <- find_object(s.objects, did),
         :ok <- require_write(obj, principal_id),
         {:ok, checkpoint} <- optional_iota_checkpoint(),
         {:ok, updated} <- build_advance(obj, principal_id, content, opts, checkpoint),
         {:ok, updated} <- sync_iota_head(updated) do
      updated = index_record(updated)
      objects = Enum.map(s.objects, fn o -> if o.did == obj.did, do: updated, else: o end)
      persist!(s.path, objects)
      state = %{s | objects: objects}

      case hydrate(updated) do
        {:ok, public} -> {:reply, {:ok, public}, state}
        {:error, _} = err -> {:reply, err, state}
      end
    else
      nil ->
        {:reply, {:error, :not_found}, s}

      {:error, :capability_denied} = err ->
        {:reply, err, s}

      {:error, _} = err ->
        {:reply, err, s}
    end
  end

  defp build_new(principal_id, content, opts, checkpoint) do
    read_entries =
      Keyword.get(opts, :read_entries) ||
        ConcreteRuntime.AccessEntries.from_principals(Keyword.get(opts, :read_list) || [])

    write_entries =
      Keyword.get(opts, :write_entries) ||
        ConcreteRuntime.AccessEntries.from_principals(Keyword.get(opts, :write_list) || [])

    read_entries = ConcreteRuntime.AccessEntries.with_creator(read_entries, principal_id)
    write_entries = ConcreteRuntime.AccessEntries.with_creator(write_entries, principal_id)

    with {:ok, read_entries} <- ConcreteRuntime.AccessEntries.ensure_non_empty(read_entries),
         {:ok, write_entries} <- ConcreteRuntime.AccessEntries.ensure_non_empty(write_entries),
         :ok <- ConcreteRuntime.AccessEntries.validate(read_entries),
         :ok <- ConcreteRuntime.AccessEntries.validate(write_entries),
         {:ok, head_cid} <-
           ConcreteRuntime.Commit.write(ipfs(),
             content: content_blob(content, opts),
             links: [],
             read: read_entries,
             write: write_entries,
             parent: nil
           ) do
      if identity_mod().configured?() do
        {:ok,
         %{
           head_cid: head_cid,
           read_entries: read_entries,
           write_entries: write_entries,
           entries: [],
           links: []
         }}
      else
        did = "did:concrete:lab:#{short_id()}"

        with {:ok, did_doc_cid} <- put_lab_did_doc(did, principal_id, head_cid) do
          {:ok,
           %{
             did: did,
             did_doc_cid: did_doc_cid,
             head_cid: head_cid,
             created_at: now(),
             updated_at: now(),
             iota_checkpoint: checkpoint,
             controller: principal_id,
             read_entries: read_entries,
             write_entries: write_entries,
             entries: [],
             links: []
           }}
        end
      end
    end
  end

  defp build_advance(obj, _principal_id, content, _opts, checkpoint) do
    _ = checkpoint

    with {:ok, parent_cid, _} <- parent_head(obj),
         {:ok, head_cid} <-
           ConcreteRuntime.Commit.advance(ipfs(), parent_cid,
             content: ConcreteRuntime.Commit.info_content(content)
           ),
         {:ok, did_doc_cid} <- maybe_put_lab_did_doc(obj, head_cid) do
      {:ok,
       obj
       |> Map.put(:did_doc_cid, did_doc_cid)
       |> Map.put(:head_cid, head_cid)
       |> Map.put(:updated_at, now())
       |> Map.put(:iota_checkpoint, checkpoint)}
    end
  end

  defp advance_links(obj, entries) do
    with {:ok, staged} <- stage_links(obj, entries),
         {:ok, synced} <- sync_iota_head(staged) do
      {:ok, index_record(synced)}
    end
  end

  defp stage_links(obj, entries) do
    with {:ok, head_cid, _} <- head_for_read(obj),
         {:ok, new_head} <- ConcreteRuntime.Commit.advance(ipfs(), head_cid, links: entries),
         {:ok, did_doc_cid} <- maybe_put_lab_did_doc(obj, new_head) do
      {:ok,
       Map.merge(obj, %{
         head_cid: new_head,
         did_doc_cid: did_doc_cid,
         entries: entries,
         links: ConcreteRuntime.Commit.project_links(entries, api_did(obj)),
         updated_at: now()
       })}
    end
  end

  defp plan(obj) do
    %{did: api_did(obj), head_cid: obj.head_cid, record: obj}
  end

  defp stage_read(obj, read_entries) do
    with {:ok, read_entries} <- ConcreteRuntime.AccessEntries.ensure_non_empty(read_entries),
         :ok <- ConcreteRuntime.AccessEntries.validate(read_entries),
         {:ok, head_cid, _} <- head_for_read(obj),
         {:ok, new_head} <- ConcreteRuntime.Commit.advance(ipfs(), head_cid, read: read_entries),
         {:ok, did_doc_cid} <- maybe_put_lab_did_doc(obj, new_head) do
      {:ok,
       Map.merge(obj, %{
         head_cid: new_head,
         did_doc_cid: did_doc_cid,
         read_entries: read_entries,
         updated_at: now()
       })}
    end
  end

  defp advance_read(obj, read_entries) do
    with {:ok, read_entries} <- ConcreteRuntime.AccessEntries.ensure_non_empty(read_entries),
         :ok <- ConcreteRuntime.AccessEntries.validate(read_entries),
         {:ok, head_cid, _} <- head_for_read(obj),
         {:ok, new_head} <- ConcreteRuntime.Commit.advance(ipfs(), head_cid, read: read_entries),
         {:ok, did_doc_cid} <- maybe_put_lab_did_doc(obj, new_head),
         {:ok, synced} <-
           sync_iota_head(
             Map.merge(obj, %{
               head_cid: new_head,
               did_doc_cid: did_doc_cid,
               read_entries: read_entries,
               updated_at: now()
             })
           ) do
      {:ok, index_record(synced)}
    end
  end

  defp put_principal(entries, public_key) do
    ConcreteRuntime.AccessEntries.with_creator(entries, public_key)
  end

  defp put_wendy(entries, %{wendy: wendy} = entry) do
    if Enum.any?(entries, &(&1.wendy == wendy)) do
      Enum.map(entries, fn existing -> if existing.wendy == wendy, do: entry, else: existing end)
    else
      entries ++ [entry]
    end
  end

  defp parent_head(obj) do
    case iota_name(obj) do
      did when is_binary(did) and did != "" ->
        head_for_read(obj)

      _ ->
        {:ok, obj.head_cid, "otp_registry"}
    end
  end

  defp maybe_put_lab_did_doc(obj, head_cid) do
    did = obj.did

    if is_binary(did) and String.starts_with?(did, "did:concrete:lab:") do
      put_lab_did_doc(did, Map.get(obj, :controller), head_cid)
    else
      {:ok, Map.get(obj, :did_doc_cid)}
    end
  end

  defp put_lab_did_doc(did, controller, head_cid) do
    ipfs().add_json(%{
      "@context" => "https://www.w3.org/ns/did/v1",
      "id" => did,
      "controller" => controller,
      "service" => [
        %{
          "id" => "#{did}#head",
          "type" => "ContentHead",
          "serviceEndpoint" => "ipfs://#{head_cid}"
        }
      ]
    })
  end

  defp hydrate(obj) do
    with {:ok, head_cid, head_source} <- head_for_read(obj),
         {:ok, loaded} <- ConcreteRuntime.Commit.load(ipfs(), head_cid) do
      text = loaded.content["text"] || ""

      {:ok,
       %{
         did: api_did(obj),
         head_cid: head_cid,
         did_doc_cid: Map.get(obj, :did_doc_cid),
         content: text,
         prolly: prolly_view(loaded.content),
         title: ConcreteRuntime.Commit.title_from_text(text),
         parent_cid: loaded.parent_cid,
         created_at: Map.get(obj, :created_at),
         updated_at: Map.get(obj, :updated_at),
         iota_checkpoint: Map.get(obj, :iota_checkpoint),
         iota_did: iota_name(obj),
         identity_object_id: Map.get(obj, :identity_object_id),
         controller_cap_id: Map.get(obj, :controller_cap_id),
         head_source: head_source,
         read_entries: loaded.read || [],
         write_entries: loaded.write || [],
         read_list: ConcreteRuntime.AccessEntries.projection(loaded.read || []),
         write_list: ConcreteRuntime.AccessEntries.projection(loaded.write || []),
         links: ConcreteRuntime.Commit.project_links(loaded.links, api_did(obj))
       }}
    end
  end

  @doc false
  def head_for_read(obj) do
    case iota_name(obj) do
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
        {:ok, obj.head_cid, "otp_registry"}
    end
  end

  @doc false
  def find_object(objects, did) when is_list(objects) and is_binary(did) do
    Enum.find(objects, fn o ->
      o.did == did or Map.get(o, :iota_did) == did or api_did(o) == did
    end)
  end

  defp api_did(obj) do
    case iota_name(obj) do
      did when is_binary(did) and did != "" -> did
      _ -> obj.did
    end
  end

  defp iota_name(obj) do
    case Map.get(obj, :iota_did) do
      did when is_binary(did) and did != "" ->
        did

      _ ->
        case Map.get(obj, :did) do
          did when is_binary(did) ->
            if String.starts_with?(did, "did:iota:"), do: did, else: nil

          _ ->
            nil
        end
    end
  end

  defp public(obj) do
    %{
      did: api_did(obj),
      iota_did: iota_name(obj),
      head_cid: Map.get(obj, :head_cid),
      identity_object_id: Map.get(obj, :identity_object_id),
      controller_cap_id: Map.get(obj, :controller_cap_id),
      read_list: ConcreteRuntime.AccessEntries.projection(Map.get(obj, :read_entries) || []),
      write_list: ConcreteRuntime.AccessEntries.projection(Map.get(obj, :write_entries) || []),
      links: Map.get(obj, :links) || []
    }
  end

  @doc false
  def attach_iota_identity(obj) do
    mod = identity_mod()

    if mod.configured?() do
      case mod.create_and_publish(head_cid: obj.head_cid) do
        {:ok, created} ->
          iota_did = created.did
          oid = created.identity_object_id

          with :ok <- mod.require_on_chain_head(iota_did, obj.head_cid) do
            {:ok,
             Map.merge(obj, %{
               did: iota_did,
               iota_did: iota_did,
               identity_object_id: oid,
               controller_cap_id: Map.get(created, :controller_cap_id)
             })}
          end

        {:error, reason} ->
          {:error, {:iota_identity_create_failed, reason}}
      end
    else
      {:ok, obj}
    end
  end

  @doc false
  def sync_iota_head(obj) do
    mod = identity_mod()

    if mod.configured?() do
      case iota_name(obj) do
        did when is_binary(did) and did != "" ->
          case move_head(mod, did, obj.head_cid, obj) do
            {:ok, resolved} ->
              with :ok <- ConcreteRuntime.IotaIdentity.match_on_chain_head(resolved, obj.head_cid) do
                {:ok, obj}
              end

            {:error, reason} ->
              {:error, {:iota_identity_update_failed, reason}}
          end

        _ ->
          {:error, :iota_did_missing}
      end
    else
      {:ok, obj}
    end
  end

  defp move_head(mod, did, cid, obj) do
    meta = %{
      "controller_cap_id" => Map.get(obj, :controller_cap_id),
      "identity_object_id" => Map.get(obj, :identity_object_id)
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

  defp require_ipfs do
    case ipfs().ping() do
      :ok -> :ok
      {:error, reason} -> {:error, {:ipfs_unavailable, reason}}
    end
  end

  defp optional_iota_checkpoint do
    case ConcreteRuntime.Iota.latest_checkpoint() do
      {:ok, cp} -> {:ok, cp}
      {:error, _} -> {:ok, nil}
    end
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

  defp persist!(path, objects) do
    if chain_configured?() do
      File.rm(path)
      :ok
    else
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, Jason.encode!(Enum.map(objects, &to_json/1), pretty: true))
    end
  end

  defp chain_configured? do
    mod = identity_mod()
    function_exported?(mod, :configured?, 0) and mod.configured?()
  end

  @doc false
  def index_record(obj) do
    case iota_name(obj) do
      did when is_binary(did) and did != "" ->
        cap =
          Map.get(obj, :controller_cap_id) ||
            ConcreteRuntime.IotaIdentity.controller_cap_id(did)

        %{
          did: did,
          iota_did: did,
          identity_object_id: Map.get(obj, :identity_object_id),
          controller_cap_id: cap,
          read_entries: Map.get(obj, :read_entries) || [],
          write_entries: Map.get(obj, :write_entries) || [],
          entries: Map.get(obj, :entries) || [],
          links: Map.get(obj, :links) || []
        }

      _ ->
        obj
    end
  end

  defp to_json(o) do
    o = index_record(o)

    case iota_name(o) do
      did when is_binary(did) and did != "" ->
        %{
          "did" => did,
          "iota_did" => did,
          "identity_object_id" => Map.get(o, :identity_object_id),
          "controller_cap_id" => Map.get(o, :controller_cap_id),
          "read_entries" => ConcreteRuntime.AccessEntries.dump(Map.get(o, :read_entries) || []),
          "write_entries" => ConcreteRuntime.AccessEntries.dump(Map.get(o, :write_entries) || []),
          "entries" => dump_entries(Map.get(o, :entries) || []),
          "links" => links_json(Map.get(o, :links) || [])
        }

      _ ->
        %{
          "did" => o.did,
          "did_doc_cid" => Map.get(o, :did_doc_cid),
          "head_cid" => Map.get(o, :head_cid),
          "controller" => Map.get(o, :controller),
          "created_at" => Map.get(o, :created_at),
          "updated_at" => Map.get(o, :updated_at),
          "iota_checkpoint" => Map.get(o, :iota_checkpoint),
          "read_entries" => ConcreteRuntime.AccessEntries.dump(Map.get(o, :read_entries) || []),
          "write_entries" => ConcreteRuntime.AccessEntries.dump(Map.get(o, :write_entries) || []),
          "entries" => dump_entries(Map.get(o, :entries) || []),
          "links" => links_json(Map.get(o, :links) || [])
        }
    end
  end

  defp from_json(m) do
    iota =
      cond do
        is_binary(m["iota_did"]) and m["iota_did"] != "" -> m["iota_did"]
        is_binary(m["did"]) and String.starts_with?(m["did"], "did:iota:") -> m["did"]
        true -> nil
      end

    if iota do
      index_record(%{
        did: iota,
        iota_did: iota,
        identity_object_id: m["identity_object_id"],
        controller_cap_id: m["controller_cap_id"],
        head_cid: m["head_cid"],
        read_entries: ConcreteRuntime.AccessEntries.load(m["read_entries"] || []),
        write_entries: ConcreteRuntime.AccessEntries.load(m["write_entries"] || []),
        entries: load_entries(m["entries"] || []),
        links: encode_links(m["links"] || [])
      })
    else
      %{
        did: m["did"],
        did_doc_cid: m["did_doc_cid"],
        head_cid: m["head_cid"],
        controller: m["controller"],
        created_at: m["created_at"],
        updated_at: m["updated_at"],
        iota_checkpoint: m["iota_checkpoint"],
        read_entries: ConcreteRuntime.AccessEntries.load(m["read_entries"] || []),
        write_entries: ConcreteRuntime.AccessEntries.load(m["write_entries"] || []),
        entries: load_entries(m["entries"] || []),
        links: encode_links(m["links"] || [])
      }
    end
  end

  defp readable?(obj, actor_id) do
    match?({:ok, _, _}, ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate")) or
      ConcreteRuntime.AccessEntries.allows?(Map.get(obj, :read_entries) || [], actor_id)
  end

  defp writable?(obj, actor_id) do
    match?({:ok, _, _}, ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate")) or
      ConcreteRuntime.AccessEntries.allows?(Map.get(obj, :write_entries) || [], actor_id)
  end

  defp content_blob(content, opts) when is_binary(content) do
    case Keyword.get(opts, :prolly) do
      spec when is_map(spec) ->
        ConcreteRuntime.Commit.prolly_content(spec, describes: Keyword.get(opts, :describes))

      _ ->
        ConcreteRuntime.Commit.info_content(content, describes: Keyword.get(opts, :describes))
    end
  end

  defp prolly_view(%{"kind" => "prolly", "root" => root} = blob) when is_binary(root) do
    %{root: root, sealed: blob["sealed"] == true, key_name: blob["key_name"]}
  end

  defp prolly_view(_), do: nil

  defp dump_entries(entries) do
    Enum.map(entries, &ConcreteRuntime.Commit.dump_entry/1)
  end

  defp load_entries(entries) do
    entries
    |> Enum.map(&ConcreteRuntime.Commit.load_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp require_write(obj, actor_id) do
    if writable?(obj, actor_id), do: :ok, else: {:error, :capability_denied}
  end

  # Wendy back-link: writer or a reader with write-info (Alice → G).
  defp require_link_write(obj, actor_id) do
    if writable?(obj, actor_id) or readable?(obj, actor_id) do
      :ok
    else
      {:error, :capability_denied}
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

  defp links_json(links) do
    Enum.map(encode_links(links), fn l -> %{"did" => l.did, "cid" => l.cid} end)
  end

  defp replace_obj(objects, old, updated) do
    Enum.map(objects, fn o -> if o.did == old.did, do: updated, else: o end)
  end

  defp short_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp now, do: DateTime.utc_now() |> DateTime.to_iso8601()
end
