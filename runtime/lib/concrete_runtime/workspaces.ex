defmodule ConcreteRuntime.Workspaces do
  @moduledoc """
  W0 / W1 / W2 orchestration. Workspaces are **data** (full GraphEdit layout)
  plus a **title** information object. Caps point at workspaces; GraphEdit
  cannot mint or widen authority. **Run** is cap-checked (Helen's **any**
  covers W1). A layout `locked` flag only means save-layout cannot add verbs
  — it is not the access control.
  """
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def genesis(attrs) when is_map(attrs) do
    # Genesis publishes one Identity per data object, leaf, and relationship.
    # A full HQDM mint adds one Identity per name. Local IOTA does those one
    # at a time, so the call is allowed four hours.
    GenServer.call(__MODULE__, {:genesis, attrs}, 4 * 60 * 60 * 1000)
  end

  def introduce_user(actor_id, attrs) when is_binary(actor_id) and is_map(attrs) do
    GenServer.call(__MODULE__, {:w1, actor_id, attrs}, 900_000)
  end

  def write_info(actor_id, attrs) when is_binary(actor_id) and is_map(attrs) do
    GenServer.call(__MODULE__, {:w2, actor_id, attrs}, 900_000)
  end

  def list(actor_id) when is_binary(actor_id) do
    GenServer.call(__MODULE__, {:list, actor_id})
  end

  def get(actor_id, workspace_id) when is_binary(actor_id) and is_binary(workspace_id) do
    GenServer.call(__MODULE__, {:get, actor_id, workspace_id})
  end

  def save_layout(actor_id, workspace_id, layout)
      when is_binary(actor_id) and is_binary(workspace_id) do
    GenServer.call(__MODULE__, {:save_layout, actor_id, workspace_id, layout}, 60_000)
  end

  def login(attrs) when is_map(attrs) do
    GenServer.call(__MODULE__, {:login, attrs}, 30_000)
  end

  def logout(actor_id) when is_binary(actor_id) do
    GenServer.call(__MODULE__, {:logout, actor_id})
  end

  def zeroise do
    GenServer.call(__MODULE__, :zeroise, 30_000)
  end

  def reset do
    GenServer.call(__MODULE__, :reset)
  end

  def install(workspaces) when is_list(workspaces) do
    GenServer.call(__MODULE__, {:install, workspaces})
  end

  def w0_layout do
    %{
      "workspace_id" => "w0",
      "locked" => false,
      "system" => true,
      "nodes" => [
        %{
          "id" => "populate",
          "title" => "Populate",
          "subtitle" => "press to copy keys from persona / inventory",
          "x" => 20,
          "y" => 220,
          "type" => "populate"
        },
        %{"id" => "username", "title" => "Username", "x" => 320, "y" => 20, "type" => "text_in"},
        %{
          "id" => "public_key",
          "title" => "Public key",
          "x" => 320,
          "y" => 220,
          "type" => "text_in"
        },
        %{
          "id" => "private_key",
          "title" => "Private key (paper)",
          "x" => 320,
          "y" => 420,
          "type" => "text_in"
        },
        %{"id" => "pin", "title" => "PIN", "x" => 320, "y" => 620, "type" => "text_in"},
        %{
          "id" => "prompt",
          "title" => "What to do",
          "subtitle" =>
            "Press Populate for keys, type a PIN, then Go / Commit. One-shot: replay fails unless you zeroise. Pass-throughs copy fields unmodified. GraphEdit cannot change these links.",
          "x" => 20,
          "y" => 620,
          "type" => "note"
        },
        %{
          "id" => "run",
          "title" => "Genesis",
          "x" => 640,
          "y" => 20,
          "type" => "commit",
          "ports" => [
            %{"id" => "username", "label" => "username → D3, D5", "in" => true, "out" => true},
            %{
              "id" => "public_key",
              "label" => "public key → D1, D3, D5",
              "in" => true,
              "out" => true
            },
            %{
              "id" => "private_key",
              "label" => "private key → Vault",
              "in" => true,
              "out" => true
            },
            %{"id" => "pin", "label" => "PIN → D4", "in" => true, "out" => true},
            %{
              "id" => "system",
              "label" => "system → D2, G, Identity",
              "in" => false,
              "out" => true
            }
          ]
        },
        %{
          "id" => "d1",
          "title" => "D1",
          "subtitle" => "will write — CoT membership",
          "x" => 980,
          "y" => 20,
          "type" => "data"
        },
        %{
          "id" => "d2",
          "title" => "D2",
          "subtitle" => "will write — this node's EK (system)",
          "x" => 980,
          "y" => 220,
          "type" => "data"
        },
        %{
          "id" => "d3",
          "title" => "D3",
          "subtitle" => "will write — pubkey ↔ username",
          "x" => 980,
          "y" => 420,
          "type" => "data"
        },
        %{
          "id" => "d4",
          "title" => "D4",
          "subtitle" => "will write — PIN (tight read)",
          "x" => 980,
          "y" => 620,
          "type" => "data"
        },
        %{
          "id" => "d5",
          "title" => "D5[King]",
          "subtitle" => "will write — discovery root",
          "x" => 980,
          "y" => 820,
          "type" => "data"
        },
        %{
          "id" => "g",
          "title" => "G",
          "subtitle" => "will write — Circle of Trust info",
          "x" => 1280,
          "y" => 420,
          "type" => "info"
        },
        %{
          "id" => "vault",
          "title" => "Vault",
          "subtitle" => "will start — import paper private key",
          "x" => 1280,
          "y" => 20,
          "type" => "process"
        },
        %{
          "id" => "identity",
          "title" => "Identity",
          "subtitle" => "will start — username + PIN child",
          "x" => 1280,
          "y" => 820,
          "type" => "process"
        }
      ],
      "wires" => [
        ["populate", "username"],
        ["populate", "public_key"],
        ["populate", "private_key"],
        wire("username", 0, "run", 0),
        wire("public_key", 0, "run", 1),
        wire("private_key", 0, "run", 2),
        wire("pin", 0, "run", 3),
        wire("run", 0, "d3", 0),
        wire("run", 0, "d5", 0),
        wire("run", 1, "d1", 0),
        wire("run", 1, "d3", 0),
        wire("run", 1, "d5", 0),
        wire("run", 2, "vault", 0),
        wire("run", 3, "d4", 0),
        wire("run", 4, "d2", 0),
        wire("run", 4, "g", 0),
        wire("run", 4, "identity", 0),
        ["g", "d1"],
        ["g", "d2"],
        ["g", "d3"],
        ["g", "d4"],
        ["g", "d5"]
      ]
    }
  end

  def w1_layout do
    %{
      "workspace_id" => "w1",
      # Layout may not be rewritten to mint verbs. Access is still cap-checked
      # (Helen’s any covers W1; Alice is denied for lack of cap, not this flag).
      "locked" => true,
      "nodes" => [
        %{
          "id" => "populate",
          "title" => "Populate",
          "subtitle" => "copy the new user's public key (never the seater)",
          "x" => 20,
          "y" => 200,
          "type" => "populate"
        },
        %{"id" => "username", "title" => "Name", "x" => 320, "y" => 40, "type" => "text_in"},
        %{
          "id" => "public_key",
          "title" => "Public key (admittee)",
          "x" => 320,
          "y" => 240,
          "type" => "text_in"
        },
        %{
          "id" => "prompt",
          "title" => "What to do",
          "subtitle" =>
            "Add a user before their first login. Generate them, G-give the public-key slip to the seated user, then Populate. Never copies the seater's keys. PIN is generated — tell the new user once.",
          "x" => 20,
          "y" => 460,
          "type" => "note"
        },
        %{
          "id" => "run",
          "title" => "Introduce user",
          "x" => 640,
          "y" => 40,
          "type" => "commit",
          "ports" => [
            %{"id" => "username", "label" => "name → D3, D5", "in" => true, "out" => true},
            %{
              "id" => "public_key",
              "label" => "public key → D1, D3, D5",
              "in" => true,
              "out" => true
            },
            %{
              "id" => "system",
              "label" => "generated PIN → D4; link G",
              "in" => false,
              "out" => true
            }
          ]
        },
        %{
          "id" => "pin",
          "title" => "PIN (show once)",
          "x" => 640,
          "y" => 480,
          "type" => "text_out"
        },
        %{
          "id" => "d1",
          "title" => "D1",
          "subtitle" => "will write — add admittee pubkey",
          "x" => 980,
          "y" => 20,
          "type" => "data"
        },
        %{
          "id" => "d3",
          "title" => "D3",
          "subtitle" => "will write — pubkey ↔ username",
          "x" => 980,
          "y" => 220,
          "type" => "data"
        },
        %{
          "id" => "d4",
          "title" => "D4",
          "subtitle" => "will write — generated PIN",
          "x" => 980,
          "y" => 420,
          "type" => "data"
        },
        %{
          "id" => "d5",
          "title" => "D5[user]",
          "subtitle" => "will write — new user's discovery root",
          "x" => 980,
          "y" => 620,
          "type" => "data"
        },
        %{
          "id" => "g",
          "title" => "G",
          "subtitle" => "will update — Wendy-link + reader",
          "x" => 1280,
          "y" => 220,
          "type" => "info"
        }
      ],
      "wires" => [
        ["populate", "username"],
        ["populate", "public_key"],
        wire("username", 0, "run", 0),
        wire("public_key", 0, "run", 1),
        wire("run", 0, "d3", 0),
        wire("run", 0, "d5", 0),
        wire("run", 1, "d1", 0),
        wire("run", 1, "d3", 0),
        wire("run", 1, "d5", 0),
        wire("run", 2, "d4", 0),
        wire("run", 2, "g", 0),
        wire("run", 2, "pin", 0)
      ]
    }
  end

  def w2_layout do
    %{
      "workspace_id" => "w2",
      # Same: GraphEdit cannot mint verbs. Alice runs W2 because she has a covering cap.
      # The Wendy-link picture is not that check.
      "locked" => true,
      "nodes" => [
        %{
          "id" => "temporary",
          "title" => "Temporary",
          "subtitle" =>
            "This is a temporary workspace for initial testing. It is not well designed.",
          "x" => 40,
          "y" => 20,
          "type" => "note"
        },
        %{"id" => "text", "title" => "Text", "x" => 40, "y" => 180, "type" => "text_in"},
        %{
          "id" => "d3",
          "title" => "D3",
          "subtitle" => "source — usernames",
          "x" => 40,
          "y" => 360,
          "type" => "data"
        },
        %{
          "id" => "access",
          "title" => "Who can read / write",
          "subtitle" => "Tick people. You start with read and write.",
          "x" => 340,
          "y" => 340,
          "type" => "people_picker",
          "input_label" => "input"
        },
        %{
          "id" => "picker",
          "title" => "Wendy-link",
          "subtitle" =>
            "Picture of the force-directed graph. Opens that graph. Output is the chosen DIDs. Not access control.",
          "x" => 40,
          "y" => 700,
          "type" => "link_picker"
        },
        %{
          "id" => "links",
          "title" => "Chosen DIDs",
          "subtitle" => "Write information takes this list.",
          "x" => 40,
          "y" => 980,
          "type" => "link_list"
        },
        %{
          "id" => "prompt",
          "title" => "What to do",
          "subtitle" =>
            "Author an information object. Auto-Wendy-links your D5. Extra links come from the picker.",
          "x" => 40,
          "y" => 1180,
          "type" => "note"
        },
        %{
          "id" => "run",
          "title" => "Write information",
          "x" => 520,
          "y" => 40,
          "type" => "commit",
          "ports" => [
            %{"id" => "text", "label" => "text → info", "in" => true, "out" => true},
            %{"id" => "readers", "label" => "readers → info", "in" => true, "out" => true},
            %{"id" => "writers", "label" => "writers → info", "in" => true, "out" => true},
            %{"id" => "link", "label" => "chosen DIDs → targets", "in" => true, "out" => true},
            %{"id" => "system", "label" => "auto-link D5", "in" => false, "out" => true}
          ]
        },
        %{
          "id" => "info",
          "title" => "Info",
          "subtitle" => "will write — new information object",
          "x" => 920,
          "y" => 40,
          "type" => "info"
        },
        %{
          "id" => "d5",
          "title" => "D5[you]",
          "subtitle" => "will link — discovery root",
          "x" => 920,
          "y" => 260,
          "type" => "data"
        },
        %{
          "id" => "target",
          "title" => "Link target",
          "subtitle" => "will link — chosen DIDs (if any)",
          "x" => 920,
          "y" => 480,
          "type" => "info"
        }
      ],
      "wires" => [
        wire("text", 0, "run", 0),
        wire("picker", 0, "links", 0),
        wire("links", 0, "run", 3),
        wire("run", 0, "info", 0),
        wire("run", 1, "info", 0),
        wire("run", 2, "info", 0),
        wire("run", 3, "target", 0),
        wire("run", 4, "d5", 0)
      ]
    }
  end

  defp wire(from, from_port, to, to_port) do
    %{"from" => from, "from_port" => from_port, "to" => to, "to_port" => to_port}
  end

  @doc """
  Names for the W2 read/write block.

  The list is whatever name list is wired into that block (`names` on the
  source). It is not a D3-only field. This beat still wires D3, and decorate
  stamps the directory onto that node.
  """
  def picker_people(layout, actor_id) when is_map(layout) and is_binary(actor_id) do
    source = wired_source(layout, "access") || %{}
    raw = source["names"] || source[:names] || source["people"] || source[:people] || []
    normalize_names(raw, actor_id)
  end

  @impl true
  def init(opts) do
    data_dir = Keyword.fetch!(opts, :data_dir)
    path = Path.join(data_dir, "workspaces.json")
    state = if chain_configured?(), do: [], else: load(path)
    {:ok, %{path: path, workspaces: state}}
  end

  @impl true
  def handle_call({:genesis, attrs}, _from, s) do
    ConcreteRuntime.Progress.begin_work("Genesis")

    try do
      case run_genesis(attrs) do
        {:ok, result, workspaces} ->
          persist!(s.path, workspaces)
          {:reply, {:ok, result}, %{s | workspaces: workspaces}}

        {:error, reason} = err when reason in [:genesis_replay, :node_powered_off] ->
          {:reply, err, s}

        {:error, {:iota_unavailable, _}} = err ->
          {:reply, err, s}

        {:error, _} = err ->
          wipe_attempt()
          {:reply, err, %{s | workspaces: []}}
      end
    after
      ConcreteRuntime.Progress.finish()
    end
  end

  def handle_call({:w1, actor_id, attrs}, _from, s) do
    ConcreteRuntime.Progress.begin_work("W1")

    try do
      {:reply, run_w1(actor_id, attrs, s.workspaces), s}
    after
      ConcreteRuntime.Progress.finish()
    end
  end

  def handle_call({:w2, actor_id, attrs}, _from, s) do
    ConcreteRuntime.Progress.begin_work("W2")

    try do
      {:reply, run_w2(actor_id, attrs), s}
    after
      ConcreteRuntime.Progress.finish()
    end
  end

  def handle_call({:list, actor_id}, _from, s) do
    {:reply, menu_for(actor_id), s}
  end

  def handle_call({:get, actor_id, workspace_id}, _from, s) do
    cond do
      workspace_id == "w0" ->
        {:reply, {:ok, %{id: "w0", locked: false, system: true, layout: w0_layout()}}, s}

      true ->
        case Enum.find(s.workspaces, &(&1.id == workspace_id)) do
          nil ->
            {:reply, {:error, :not_found}, s}

          w ->
            if can_run?(actor_id, w.id) or bootstrap?(actor_id) do
              {:reply, {:ok, public_ws(w, actor_id)}, s}
            else
              {:reply, {:error, :capability_denied}, s}
            end
        end
    end
  end

  def handle_call({:save_layout, actor_id, workspace_id, _layout}, _from, s) do
    _ = actor_id

    reply =
      case Enum.find(s.workspaces, &(&1.id == workspace_id)) do
        nil when workspace_id == "w0" ->
          {:error, :graph_locked}

        nil ->
          {:error, :not_found}

        %{locked: true} ->
          {:error, :graph_locked}

        _ ->
          {:error, :graph_locked}
      end

    {:reply, reply, s}
  end

  def handle_call({:login, attrs}, _from, s) do
    {:reply, do_login(attrs), s}
  end

  def handle_call({:logout, actor_id}, _from, s) do
    cur = ConcreteRuntime.Session.current()

    reply =
      if cur.logged_in and (cur.principal_id == actor_id or bootstrap?(actor_id)) do
        ConcreteRuntime.Session.clear()
        :ok
      else
        {:error, :not_current_session}
      end

    {:reply, reply, s}
  end

  def handle_call(:zeroise, _from, s) do
    ConcreteRuntime.Session.clear()
    ConcreteRuntime.NodeSupervisor.terminate_all()
    ConcreteRuntime.Bootstrap.reset_empty()
    ConcreteRuntime.DataObjects.reset()
    ConcreteRuntime.InfoObjects.reset()
    ConcreteRuntime.UserDirectory.reset()
    persist!(s.path, [])
    ConcreteRuntime.Lab.mark_zeroised()
    {:reply, :ok, %{s | workspaces: []}}
  end

  def handle_call(:reset, _from, s) do
    persist!(s.path, [])
    {:reply, :ok, %{s | workspaces: []}}
  end

  def handle_call({:install, workspaces}, _from, s) do
    persist!(s.path, workspaces)
    {:reply, :ok, %{s | workspaces: workspaces}}
  end

  defp run_genesis(attrs) do
    with :ok <- require_naming_backend(),
         :ok <- ConcreteRuntime.Bootstrap.ensure_can_genesis(),
         {:ok, helen} <- ConcreteRuntime.Bootstrap.begin_genesis(attrs),
         :ok <-
           ConcreteRuntime.Vault.ensure_import(
             helen.id,
             to_string(attrs[:private_key] || attrs["private_key"])
           ),
         {:ok, ek} <- ConcreteRuntime.Lab.ek_public_key(),
         pin <- to_string(attrs[:pin] || attrs["pin"]),
         :ok <- ConcreteRuntime.Progress.note("D1"),
         {:ok, d1} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "d1",
             ConcreteRuntime.Directories.empty_set("Membership"),
             []
           ),
         :ok <- ConcreteRuntime.Progress.note("D2"),
         {:ok, d2} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "d2",
             ConcreteRuntime.Directories.empty_set("Node"),
             []
           ),
         :ok <- ConcreteRuntime.Progress.note("D3"),
         {:ok, d3} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "d3",
             ConcreteRuntime.Directories.empty_set("DisplayName"),
             []
           ),
         :ok <- ConcreteRuntime.Progress.note("D4"),
         {:ok, d4} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "d4",
             ConcreteRuntime.Directories.empty_set("Pin"),
             []
           ),
         :ok <- ConcreteRuntime.Progress.note("D5"),
         {:ok, d5} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "d5",
             %{"kind" => "individual", "class" => "DiscoveryRoot"},
             []
           ),
         ds <- [d1, d2, d3, d4, d5],
         :ok <- ConcreteRuntime.Progress.note("G"),
         {:ok, g} <-
           ConcreteRuntime.InfoObjects.create(helen.id, "Circle of Trust",
             read_list: [helen.id],
             write_list: [helen.id]
           ),
         :ok <- mint_named_leaf(helen.id, "d1", d1.did, true),
         :ok <- mint_named_leaf(helen.id, "d2", d2.did, true),
         :ok <- mint_named_leaf(helen.id, "d3", d3.did, true),
         :ok <- mint_named_leaf(helen.id, "d4", d4.did, true),
         :ok <- mint_named_leaf(helen.id, "d5", d5.did, true),
         :ok <- mint_named_leaf(helen.id, "G", g.did, false),
         :ok <- link_each(helen.id, ds, g.did),
         {:ok, menu} <- seed_workspace(helen, "menu", "Menu", menu_layout()),
         {:ok, w1} <- seed_workspace(helen, "w1", "Introduce user", w1_layout()),
         {:ok, w2} <- seed_workspace(helen, "w2", "Write information", w2_layout()),
         {:ok, discovery} <- seed_workspace(helen, "discovery", "Discovery", discovery_layout()),
         :ok <- relate_ok(helen.id, g.did, menu.title_did, false),
         :ok <- relate_ok(helen.id, g.did, w1.title_did, false),
         :ok <- relate_ok(helen.id, g.did, w2.title_did, false),
         :ok <- relate_ok(helen.id, g.did, discovery.title_did, false),
         :ok <- ConcreteRuntime.Bootstrap.remember_d5(helen.id, d5.did),
         {:ok, foundation} <- ConcreteRuntime.Foundation.publish(helen.id, g.did),
         {:ok, hqdm} <- ConcreteRuntime.Hqdm.publish(helen.id, g.did),
         :ok <-
           ConcreteRuntime.Foundation.cite_class_of_class(helen.id, foundation.did, hqdm.did),
         :ok <- grant_any(helen.id, foundation.did, hqdm.did),
         :ok <- grant_helen_caps(helen.id, [menu, w1, w2, discovery]),
         {:ok, types} <-
           ConcreteRuntime.DataTypes.publish(helen.id, g.did, foundation.did, hqdm.did),
         {:ok, _} <-
           ConcreteRuntime.Directories.enrol_founder(helen.id, %{
             public_key: helen.id,
             username: helen.display_name,
             pin: pin,
             ek: ek,
             d1: d1.did,
             d2: d2.did,
             d3: d3.did,
             d4: d4.did,
             d5: d5.did,
             describes: %{"did" => types.did, "cid" => types.cid}
           }),
         :ok <- describe_capabilities(helen.id, types),
         {:ok, _} <- ConcreteRuntime.IdentityProcess.ensure_started(),
         {:ok, _} <-
           ConcreteRuntime.Session.put(helen, ConcreteRuntime.IdentityProcess.passing_abw()),
         cot <- %{
           "g_did" => g.did,
           "d1_did" => d1.did,
           "d2_did" => d2.did,
           "d3_did" => d3.did,
           "d4_did" => d4.did,
           "d5" => %{helen.id => d5.did},
           "hqdm_did" => hqdm.did,
           "foundation_did" => foundation.did,
           "data_types_did" => types.did
         },
         :ok <- ConcreteRuntime.CotRoot.commit(g.identity_object_id || g.did),
         :ok <- ConcreteRuntime.Bootstrap.finish_genesis(cot) do
      workspaces = [menu, w1, w2, discovery]

      {:ok,
       %{
         principal: Map.take(helen, [:id, :display_name, :role, :public_key]),
         g_did: g.did,
         d1_did: d1.did,
         d2_did: d2.did,
         d3_did: d3.did,
         d4_did: d4.did,
         d5_did: d5.did,
         ek_public_key: ek,
         workspaces:
           Enum.map(workspaces, &Map.take(&1, [:id, :data_did, :data_cid, :title_did, :locked]))
       }, workspaces}
    end
  end

  defp run_w1(actor_id, attrs, workspaces) do
    cot = ConcreteRuntime.Bootstrap.cot_index()
    known_d5 = MapSet.new(Map.values(cot["d5"] || %{}))

    snaps = %{
      boot: ConcreteRuntime.Bootstrap.export_state(),
      d1: ConcreteRuntime.DataObjects.snapshot(cot["d1_did"]),
      d3: ConcreteRuntime.DataObjects.snapshot(cot["d3_did"]),
      d4: ConcreteRuntime.DataObjects.snapshot(cot["d4_did"]),
      g: ConcreteRuntime.InfoObjects.snapshot(cot["g_did"]),
      data_dids: MapSet.new(ConcreteRuntime.DataObjects.all_dids()),
      info_dids: MapSet.new(ConcreteRuntime.InfoObjects.all_dids())
    }

    case w1_apply(actor_id, attrs, cot, workspaces) do
      {:ok, _} = ok ->
        ok

      {:error, _} = err ->
        restore_w1(snaps, known_d5)
        err
    end
  end

  defp w1_apply(actor_id, attrs, cot, workspaces) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "run-workspace", "w1"),
         {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "introduce-user", "w1"),
         :ok <- ConcreteRuntime.Vault.require_usable(actor_id),
         username <- String.trim(to_string(attrs[:username] || attrs["username"] || "")),
         public_key <- String.trim(to_string(attrs[:public_key] || attrs["public_key"] || "")),
         true <- username != "" or {:error, :username_required},
         true <- String.starts_with?(public_key, "mldsa87:") or {:error, :public_key_required},
         {:ok, alice} <-
           ConcreteRuntime.Bootstrap.add_principal(actor_id, %{
             username: username,
             public_key: public_key
           }),
         pin <- five_digit_pin(),
         {:ok, _} <- append_d1(actor_id, cot["d1_did"], alice.id),
         {:ok, _} <- append_d3(actor_id, cot["d3_did"], alice.id, username),
         {:ok, _} <- append_d4(actor_id, cot["d4_did"], alice.id, pin),
         :ok <- ConcreteRuntime.Progress.note("Alice D5"),
         {:ok, d5} <-
           ConcreteRuntime.DataObjects.create(
             actor_id,
             "d5",
             %{
               "kind" => "individual",
               "class" => "DiscoveryRoot",
               "person" => ConcreteRuntime.Directories.person_for_key(alice.id),
               "public_key" => alice.id,
               "username" => username
             },
             [],
             describes: data_type_citation()
           ),
         :ok <- mint_named_leaf(actor_id, "d5", d5.did, true),
         :ok <- relate_ok(actor_id, cot["g_did"], d5.did, true),
         :ok <- add_reader_to_g(actor_id, cot["g_did"], alice.id),
         :ok <- ConcreteRuntime.Bootstrap.remember_d5(alice.id, d5.did),
         :ok <- grant_alice(actor_id, alice.id, workspaces) do
      {:ok,
       %{
         principal: Map.take(alice, [:id, :display_name, :role, :public_key]),
         pin: pin,
         d5_did: d5.did
       }}
    else
      false -> {:error, :invalid}
      {:error, _} = err -> err
      other -> {:error, other}
    end
  end

  defp restore_w1(snaps, known_d5) do
    ConcreteRuntime.Bootstrap.restore_state(snaps.boot)
    ConcreteRuntime.DataObjects.restore(snaps.d1)
    ConcreteRuntime.DataObjects.restore(snaps.d3)
    ConcreteRuntime.DataObjects.restore(snaps.d4)
    ConcreteRuntime.InfoObjects.restore(snaps.g)
    drop_new_dids(snaps.data_dids, snaps.info_dids)
    _ = known_d5
  end

  defp drop_new_dids(known_data, known_info) do
    Enum.each(ConcreteRuntime.DataObjects.all_dids(), fn did ->
      if did not in known_data, do: ConcreteRuntime.DataObjects.drop(did)
    end)

    Enum.each(ConcreteRuntime.InfoObjects.all_dids(), fn did ->
      if did not in known_info, do: ConcreteRuntime.InfoObjects.drop(did)
    end)
  end

  defp run_w2(actor_id, attrs) do
    text = to_string(attrs[:text] || attrs["text"] || attrs[:content] || attrs["content"] || "")

    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "run-workspace", "w2"),
         {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "write-info"),
         :ok <- ConcreteRuntime.Vault.require_usable(actor_id),
         {:ok, readers} <- names_to_keys(attrs[:readers] || attrs["readers"] || []),
         {:ok, writers} <- names_to_keys(attrs[:writers] || attrs["writers"] || []),
         true <- String.trim(text) != "" or {:error, :content_required},
         cot <- ConcreteRuntime.Bootstrap.cot_index(),
         d5_did when is_binary(d5_did) <- d5_for(cot, actor_id),
         link_dids = extra_link_dids(attrs, d5_did),
         {:ok, link_dids} <- accept_links(actor_id, link_dids) do
      readers = Enum.uniq(readers ++ [actor_id])
      writers = Enum.uniq(writers ++ [actor_id])
      d5_snap = ConcreteRuntime.DataObjects.snapshot(d5_did)
      target_snaps = Enum.map(link_dids, &snapshot_link_target/1)
      known_info = MapSet.new(ConcreteRuntime.InfoObjects.all_dids())

      case w2_commit(actor_id, text, readers, writers, link_dids, d5_did) do
        {:ok, obj} ->
          {:ok, obj}

        {:error, reason} ->
          rollback_w2(known_info, d5_snap, target_snaps)
          {:error, reason}
      end
    else
      nil -> {:error, :no_d5}
      false -> {:error, :content_required}
      {:error, _} = err -> err
    end
  end

  defp w2_commit(actor_id, text, readers, writers, link_dids, d5_did) do
    case ConcreteRuntime.InfoObjects.create(actor_id, text,
           read_list: readers,
           write_list: writers
         ) do
      {:error, _} = err ->
        err

      {:ok, obj} ->
        with :ok <- mint_named_leaf(actor_id, info_title(text), obj.did, false),
             :ok <- relate_ok(actor_id, obj.did, d5_did, true),
             :ok <- link_others(actor_id, obj.did, link_dids),
             {:ok, fresh} <- ConcreteRuntime.InfoObjects.get(actor_id, obj.did) do
          {:ok, fresh}
        else
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp rollback_w2(known_info, d5_snap, target_snaps) do
    Enum.each(ConcreteRuntime.InfoObjects.all_dids(), fn did ->
      if did not in known_info, do: ConcreteRuntime.InfoObjects.drop(did)
    end)

    ConcreteRuntime.DataObjects.restore(d5_snap)

    Enum.each(target_snaps, fn snap ->
      restore_link_target(nil, snap)
    end)
  end

  defp snapshot_link_target(link) when link in [nil, ""], do: nil

  defp snapshot_link_target(link_did) do
    case ConcreteRuntime.DataObjects.record(link_did) do
      rec when is_map(rec) -> {:data, rec}
      _ -> {:info, ConcreteRuntime.InfoObjects.snapshot(link_did)}
    end
  end

  defp restore_link_target(_link, nil), do: :ok
  defp restore_link_target(_link, {:data, rec}), do: ConcreteRuntime.DataObjects.restore(rec)
  defp restore_link_target(_link, {:info, rec}), do: ConcreteRuntime.InfoObjects.restore(rec)

  # Author D5 is linked by the commit itself. A picker selection of that same
  # DID is not a second target, and the picture never grants read or write.
  defp extra_link_dids(attrs, d5_did) do
    many = attrs[:link_dids] || attrs["link_dids"] || []
    one = attrs[:link_did] || attrs["link_did"]

    (List.wrap(many) ++ List.wrap(one))
    |> Enum.map(&did_string/1)
    |> Enum.reject(&(&1 in ["", d5_did]))
    |> Enum.uniq()
  end

  defp did_string(did) when is_binary(did), do: String.trim(did)
  defp did_string(_), do: ""

  # A name that cannot take the Wendy-link fails the whole write. Neither end
  # is stored, and the error names that DID. Payload-write is not this check.
  defp accept_links(actor_id, dids) do
    Enum.reduce_while(dids, {:ok, []}, fn did, {:ok, ok} ->
      case prevalidate_link(actor_id, did) do
        :ok ->
          {:cont, {:ok, ok ++ [did]}}

        {:error, reason} ->
          {:halt, {:error, {:link_refused, did, reason}}}
      end
    end)
  end

  defp info_title(text) do
    title =
      text
      |> to_string()
      |> String.split(~r/\R/u, parts: 2)
      |> List.first()
      |> String.trim()
      |> String.slice(0, 48)

    if title == "", do: "info", else: title
  end

  defp prevalidate_link(_actor_id, link) when link in [nil, ""], do: :ok

  defp prevalidate_link(actor_id, link_did) do
    cond do
      rec = ConcreteRuntime.DataObjects.record(link_did) ->
        ConcreteRuntime.DataObjects.link_permitted?(actor_id, rec)

      obj = ConcreteRuntime.InfoObjects.index_get(link_did) ->
        ConcreteRuntime.InfoObjects.link_permitted?(obj, actor_id)

      true ->
        {:error, :not_found}
    end
  end

  defp do_login(attrs) do
    username = String.trim(to_string(attrs[:username] || attrs["username"] || ""))
    pin = String.trim(to_string(attrs[:pin] || attrs["pin"] || ""))
    private_key = to_string(attrs[:private_key] || attrs["private_key"] || "")

    cur = ConcreteRuntime.Session.current()

    cond do
      not ConcreteRuntime.Lab.powered?() ->
        {:error, :node_powered_off}

      cur.logged_in and cur.username != username ->
        {:error, :session_occupied}

      String.trim(private_key) == "" ->
        {:error, :missing_private_key}

      not five_digit_pin?(pin) ->
        {:error, :pin_invalid}

      true ->
        with {:ok, principal} <- ConcreteRuntime.IdentityProcess.verify(username, pin),
             true <-
               ConcreteRuntime.Bootstrap.has_cap?(principal.id, "use-vault", principal.id) or
                 {:error, :capability_denied},
             :ok <- ConcreteRuntime.Vault.ensure_import(principal.id, private_key),
             abw <- ConcreteRuntime.IdentityProcess.passing_abw(),
             {:ok, session} <- ConcreteRuntime.Session.put(principal, abw) do
          {:ok,
           %{
             session: session,
             principal: Map.take(principal, [:id, :display_name, :public_key]),
             vault: ConcreteRuntime.Vault.status(principal.id),
             note: "starting a workspace is signed (ADR 0016)"
           }}
        end
    end
  end

  defp seed_workspace(helen, id, title, layout) do
    with :ok <- ConcreteRuntime.Progress.note("Workspace #{id}"),
         {:ok, title_obj} <-
           ConcreteRuntime.InfoObjects.create(helen.id, title,
             read_list: [helen.id],
             write_list: [helen.id]
           ),
         :ok <- mint_named_leaf(helen.id, "workspace-title-#{id}", title_obj.did, false),
         {:ok, data} <-
           ConcreteRuntime.DataObjects.create(
             helen.id,
             "workspace",
             %{workspace_id: id, locked: layout["locked"], layout: layout},
             []
           ),
         :ok <- mint_named_leaf(helen.id, "workspace", data.did, true),
         :ok <- relate_ok(helen.id, title_obj.did, data.did, true) do
      live = ConcreteRuntime.DataObjects.record(data.did)

      {:ok,
       %{
         id: id,
         data_did: data.did,
         data_cid: (live && live.cid) || data.cid,
         title_did: title_obj.did,
         locked: layout["locked"] == true,
         system: false,
         layout: layout
       }}
    end
  end

  defp grant_any(helen_id, foundation_did, hqdm_did) do
    meaning =
      Enum.map([foundation_did, hqdm_did], fn did ->
        rec = ConcreteRuntime.DataObjects.record(did)
        %{"did" => did, "cid" => rec.cid}
      end)

    case ConcreteRuntime.Bootstrap.grant(helen_id, %{
           holder: helen_id,
           verb: "any",
           resource: "*",
           meaning: meaning
         }) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp grant_helen_caps(helen_id, workspaces) do
    cid = fn id ->
      ws = Enum.find(workspaces, &(&1.id == id))
      ws && ws.data_cid
    end

    grant_each(helen_id, [
      %{
        holder: helen_id,
        verb: "run-workspace",
        resource: "menu",
        title: "Menu",
        workspace_cid: cid.("menu")
      },
      %{holder: helen_id, verb: "introduce-user", resource: "w1", workspace_cid: cid.("w1")},
      %{
        holder: helen_id,
        verb: "run-workspace",
        resource: "w1",
        title: "Introduce user",
        workspace_cid: cid.("w1")
      },
      %{
        holder: helen_id,
        verb: "run-workspace",
        resource: "w2",
        title: "Write information",
        workspace_cid: cid.("w2")
      },
      %{
        holder: helen_id,
        verb: "run-workspace",
        resource: "discovery",
        title: "Discovery",
        workspace_cid: cid.("discovery")
      },
      %{holder: helen_id, verb: "write-info", resource: "*"},
      %{holder: helen_id, verb: "use-vault", resource: helen_id}
    ])
  end

  defp grant_alice(actor_id, alice_id, workspaces) do
    cid = fn id ->
      ws = Enum.find(workspaces, &(&1.id == id))
      ws && ws.data_cid
    end

    grant_each(actor_id, [
      %{holder: alice_id, verb: "home", resource: "*"},
      %{holder: alice_id, verb: "write-info", resource: "*"},
      %{holder: alice_id, verb: "use-vault", resource: alice_id},
      %{
        holder: alice_id,
        verb: "run-workspace",
        resource: "menu",
        title: "Menu",
        workspace_cid: cid.("menu")
      },
      %{
        holder: alice_id,
        verb: "run-workspace",
        resource: "w2",
        title: "Write information",
        workspace_cid: cid.("w2")
      },
      %{
        holder: alice_id,
        verb: "run-workspace",
        resource: "discovery",
        title: "Discovery",
        workspace_cid: cid.("discovery")
      }
    ])
  end

  defp grant_each(actor_id, caps) do
    Enum.reduce_while(caps, :ok, fn cap, :ok ->
      case ConcreteRuntime.Bootstrap.grant(actor_id, cap) do
        {:ok, _} -> {:cont, :ok}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp menu_for(actor_id) do
    with {:ok, _, _} <- ConcreteRuntime.Bootstrap.authorize(actor_id, "run-workspace", "menu") do
      {:ok, menu_entries(actor_id)}
    end
  end

  defp menu_entries(actor_id) do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    d5 = (cot["d5"] || %{})[actor_id]
    root = is_binary(d5) && ConcreteRuntime.DataObjects.record(d5)

    links = if root, do: root.links || [], else: []

    links
    |> Enum.flat_map(fn link ->
      did = link[:did] || link["did"]
      rec = is_binary(did) && ConcreteRuntime.DataObjects.record(did)
      payload = rec && rec.payload

      if is_map(payload) and payload["kind"] == "capability" and
           payload["verb"] == "run-workspace" and payload["holder"] == actor_id and
           payload["resource"] != "menu" do
        [%{id: payload["resource"], title: title_for(actor_id, rec), verb: "run-workspace"}]
      else
        []
      end
    end)
  end

  defp title_for(actor_id, cap) do
    Enum.find_value(cap.links || [], fn link ->
      did = link[:did] || link["did"]

      case is_binary(did) && ConcreteRuntime.InfoObjects.get(actor_id, did) do
        {:ok, %{content: text}} when is_binary(text) and text != "" -> text
        _ -> nil
      end
    end) || cap.payload["resource"]
  end

  defp menu_layout do
    %{
      "locked" => true,
      "nodes" => [%{"id" => "menu", "type" => "note", "title" => "Menu", "x" => 40, "y" => 20}]
    }
  end

  defp discovery_layout do
    %{
      "locked" => true,
      "nodes" => [
        %{"id" => "mesh", "type" => "note", "title" => "Discovery", "x" => 40, "y" => 20}
      ]
    }
  end

  defp mint_named_leaf(actor_id, text, did, everyone) do
    ConcreteRuntime.Progress.note("Leaf #{text}")

    case ConcreteRuntime.WendyLinks.leaf(actor_id, text, did, everyone: everyone) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp relate_ok(actor_id, left, right, everyone) do
    ConcreteRuntime.Progress.note("Link")

    case ConcreteRuntime.WendyLinks.relate(actor_id, left, right, everyone: everyone) do
      {:ok, _} -> :ok
      {:error, _} = err -> err
    end
  end

  defp link_each(actor_id, ds, g_did) do
    Enum.reduce_while(ds, :ok, fn d, :ok ->
      case relate_ok(actor_id, g_did, d.did, true) do
        :ok -> {:cont, :ok}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp append_d1(actor_id, did, pk) do
    person = ConcreteRuntime.Directories.person_for_key(pk)

    with {:ok, person_did} <- ensure_person(actor_id, pk, person) do
      ConcreteRuntime.Directories.ensure_member(actor_id, did, "Membership", %{
        person: person_did
      })
    end
  end

  defp append_d3(actor_id, did, pk, username) do
    person = ConcreteRuntime.Directories.person_for_key(pk)

    with {:ok, person_did} <- ensure_person(actor_id, pk, person) do
      ConcreteRuntime.Directories.ensure_member(actor_id, did, "DisplayName", %{
        person: person_did,
        username: username
      })
    end
  end

  defp append_d4(actor_id, did, pk, pin) do
    person = ConcreteRuntime.Directories.person_for_key(pk)

    with {:ok, person_did} <- ensure_person(actor_id, pk, person) do
      ConcreteRuntime.Directories.ensure_member(actor_id, did, "Pin", %{
        person: person_did,
        pin: pin
      })
    end
  end

  defp ensure_person(_actor_id, _pk, person) when is_binary(person), do: {:ok, person}

  defp ensure_person(actor_id, pk, _) do
    describes = data_type_citation()

    with {:ok, made} <-
           ConcreteRuntime.DataObjects.create(
             actor_id,
             "Person",
             %{"kind" => "individual", "class" => "Person"},
             [],
             describes: describes
           ),
         {:ok, _} <-
           ConcreteRuntime.DataObjects.create(
             actor_id,
             "PublicKey",
             %{
               "kind" => "individual",
               "class" => "PublicKey",
               "person" => made.did,
               "public_key" => pk
             },
             [],
             describes: describes
           ) do
      {:ok, made.did}
    end
  end

  defp data_type_citation do
    cot = ConcreteRuntime.Bootstrap.cot_index() || %{}
    did = cot["data_types_did"]
    rec = is_binary(did) && ConcreteRuntime.DataObjects.record(did)
    if rec, do: %{"did" => did, "cid" => rec.cid}, else: nil
  end

  defp describe_capabilities(actor_id, types) do
    block = ConcreteRuntime.DataObjects.record(types.did)
    citation = %{"did" => types.did, "cid" => types.cid}

    meaning =
      [citation, block && block.payload["foundation"], block && block.payload["hqdm"]]
      |> Enum.filter(fn
        %{"did" => did, "cid" => cid} when is_binary(did) and is_binary(cid) -> true
        _ -> false
      end)

    with :ok <- write_capability_meaning(actor_id, citation, meaning) do
      caps =
        ConcreteRuntime.DataObjects.records()
        |> Enum.flat_map(fn rec ->
          case ConcreteRuntime.Capabilities.projection(rec) do
            nil -> []
            view -> [view]
          end
        end)

      if caps != [] do
        ConcreteRuntime.Bootstrap.adopt_capabilities(caps)
      end

      :ok
    end
  end

  defp write_capability_meaning(actor_id, citation, meaning) do
    Enum.reduce_while(ConcreteRuntime.DataObjects.records(), :ok, fn rec, :ok ->
      if rec.payload["kind"] == "capability" do
        payload =
          rec.payload
          |> Map.put("class", "Capability")
          |> Map.put("meaning", meaning)

        case ConcreteRuntime.DataObjects.update(actor_id, rec.did, payload, rec.links,
               describes: citation
             ) do
          {:ok, _} -> {:cont, :ok}
          {:error, _} = err -> {:halt, err}
        end
      else
        {:cont, :ok}
      end
    end)
  end

  defp add_reader_to_g(actor_id, g_did, pk) do
    ConcreteRuntime.InfoObjects.add_reader(actor_id, g_did, pk)
  end

  defp names_to_keys(list) when is_list(list) do
    Enum.reduce_while(list, {:ok, []}, fn entry, {:ok, acc} ->
      name = to_string(entry) |> String.trim()

      cond do
        name == "" ->
          {:cont, {:ok, acc}}

        true ->
          case ConcreteRuntime.DataObjects.lookup_username(name) do
            {:ok, pair} -> {:cont, {:ok, acc ++ [pair.public_key]}}
            _ -> {:halt, {:error, :unknown_username}}
          end
      end
    end)
  end

  defp names_to_keys(_), do: {:error, :unknown_username}

  defp link_others(actor_id, new_did, link_dids) do
    Enum.reduce_while(link_dids, :ok, fn did, :ok ->
      case maybe_link_other(actor_id, new_did, did) do
        :ok -> {:cont, :ok}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp maybe_link_other(_actor, _new_did, link) when link in [nil, ""], do: :ok

  defp maybe_link_other(actor_id, new_did, link_did) do
    everyone = ConcreteRuntime.DataObjects.early_data?(link_did)

    case ConcreteRuntime.WendyLinks.relate(actor_id, new_did, link_did, everyone: everyone) do
      {:ok, _} -> :ok
      {:error, {:link_refused, _, _}} = err -> err
      {:error, reason} -> {:error, {:link_refused, link_did, reason}}
    end
  end

  defp d5_for(cot, actor_id) do
    d5 = cot["d5"] || %{}
    d5[actor_id]
  end

  defp can_run?(actor_id, workspace_id) do
    match?(
      {:ok, _, _},
      ConcreteRuntime.Bootstrap.authorize(actor_id, "run-workspace", workspace_id)
    )
  end

  defp bootstrap?(actor_id) do
    match?({:ok, _, _}, ConcreteRuntime.Bootstrap.authorize(actor_id, "mutate"))
  end

  defp public_ws(w, actor_id) do
    cot = ConcreteRuntime.Bootstrap.cot_index()

    %{
      id: w.id,
      data_did: w.data_did,
      data_cid: workspace_cid(w),
      title_did: w.title_did,
      locked: w.locked,
      layout: workspace_layout(w, actor_id),
      usernames: if(w.id == "w2", do: ConcreteRuntime.DataObjects.usernames(), else: []),
      g_did: cot["g_did"],
      runnable: can_run?(actor_id, w.id)
    }
  end

  defp workspace_cid(w) do
    case ConcreteRuntime.DataObjects.record(w.data_did) do
      %{cid: cid} when is_binary(cid) -> cid
      _ -> Map.get(w, :data_cid)
    end
  end

  defp workspace_layout(w, actor_id) do
    # Locked graphs are server-authored; serve the current layout so UX
    # iteration does not require re-genesis.
    layout =
      if Map.get(w, :locked) == true do
        layout_for(w.id)
      else
        case ConcreteRuntime.DataObjects.record(w.data_did) do
          %{payload: payload} ->
            payload["layout"] || payload[:layout] || w.layout || layout_for(w.id)

          _ ->
            w.layout || layout_for(w.id)
        end
      end

    if w.id == "w2" do
      decorate_w2(layout, ConcreteRuntime.DataObjects.usernames(), actor_id)
    else
      layout
    end
  end

  # The read/write block takes whatever name list is wired into it. This beat
  # still wires D3 and stamps the directory onto that node. Read list and write
  # list are the block's outputs into Write information. The author is marked
  # so the veneer can pre-tick them. Choosing Wendy-links does not grant access.
  defp decorate_w2(layout, usernames, actor_id) do
    nodes =
      Enum.map(layout["nodes"] || [], fn node ->
        if node["id"] == "d3" and not is_list(node["names"]) do
          Map.put(node, "names", directory_names(usernames))
        else
          node
        end
      end)

    wires = (layout["wires"] || []) ++ [wire("d3", 0, "access", 0)]
    layout = %{layout | "nodes" => nodes, "wires" => wires}
    picked = picker_people(layout, actor_id)

    nodes =
      Enum.map(layout["nodes"], fn node ->
        if node["id"] == "access", do: Map.put(node, "people", picked), else: node
      end)

    # GraphEdit port numbers count enabled ports on that side, not child
    # slots. Read list is the first right-hand port. Write list is the second.
    wires =
      layout["wires"] ++
        [
          wire("access", 0, "run", 1),
          wire("access", 1, "run", 2)
        ]

    %{layout | "nodes" => nodes, "wires" => wires}
  end

  defp directory_names(usernames) do
    Enum.map(usernames, fn user ->
      %{"username" => name_of(user), "public_key" => key_of(user)}
    end)
  end

  defp wired_source(layout, target) do
    from_id =
      Enum.find_value(layout["wires"] || [], fn
        %{"to" => ^target, "from" => from} -> from
        _ -> nil
      end)

    Enum.find(layout["nodes"] || [], &(&1["id"] == from_id))
  end

  defp normalize_names(list, actor_id) when is_list(list) do
    Enum.flat_map(list, fn entry ->
      case name_entry(entry) do
        {"", _} ->
          []

        {name, key} ->
          [
            %{
              "username" => name,
              "public_key" => key,
              "self" => key != "" and key == actor_id
            }
          ]
      end
    end)
  end

  defp normalize_names(_, _), do: []

  defp name_entry(%{"username" => name} = entry) do
    {to_string(name) |> String.trim(), key_of(entry)}
  end

  defp name_entry(%{username: name} = entry) do
    {to_string(name) |> String.trim(), key_of(entry)}
  end

  defp name_entry(name) when is_binary(name), do: {String.trim(name), ""}
  defp name_entry(_), do: {"", ""}

  defp name_of(%{"username" => name}), do: to_string(name)
  defp name_of(%{username: name}), do: to_string(name)
  defp name_of(name) when is_binary(name), do: name
  defp name_of(_), do: ""

  defp key_of(%{"public_key" => key}) when not is_nil(key), do: to_string(key)
  defp key_of(%{public_key: key}) when not is_nil(key), do: to_string(key)
  defp key_of(_), do: ""

  defp layout_for("w1"), do: w1_layout()
  defp layout_for("w2"), do: w2_layout()
  defp layout_for(_), do: %{}

  defp require_naming_backend do
    mod = Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)

    if function_exported?(mod, :configured?, 0) and mod.configured?() do
      case ConcreteRuntime.Iota.ping() do
        :ok -> :ok
        {:error, reason} -> {:error, {:iota_unavailable, reason}}
      end
    else
      :ok
    end
  end

  defp wipe_attempt do
    ConcreteRuntime.NodeSupervisor.terminate_all()
    ConcreteRuntime.Bootstrap.abort_genesis()
    ConcreteRuntime.DataObjects.reset()
    ConcreteRuntime.InfoObjects.reset()
    ConcreteRuntime.UserDirectory.reset()
    ConcreteRuntime.Session.clear()
  end

  defp five_digit_pin do
    n = rem(:binary.decode_unsigned(:crypto.strong_rand_bytes(4)), 90_000) + 10_000
    Integer.to_string(n)
  end

  defp five_digit_pin?(pin) when is_binary(pin), do: String.match?(pin, ~r/^\d{5}$/)
  defp five_digit_pin?(_), do: false

  defp load(path) do
    if File.exists?(path) do
      path
      |> File.read!()
      |> Jason.decode!()
      |> Enum.map(&ws_from_json/1)
    else
      []
    end
  end

  defp persist!(path, workspaces) do
    if chain_configured?() do
      File.rm(path)
      :ok
    else
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, Jason.encode!(Enum.map(workspaces, &ws_to_json/1), pretty: true))
    end
  end

  defp chain_configured? do
    mod = Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)
    function_exported?(mod, :configured?, 0) and mod.configured?()
  end

  defp ws_to_json(w) do
    %{
      "id" => w.id,
      "data_did" => w.data_did,
      "data_cid" => Map.get(w, :data_cid),
      "title_did" => w.title_did,
      "locked" => w.locked,
      "system" => Map.get(w, :system, false),
      "layout" => w.layout
    }
  end

  defp ws_from_json(m) do
    %{
      id: m["id"],
      data_did: m["data_did"],
      data_cid: m["data_cid"],
      title_did: m["title_did"],
      locked: m["locked"],
      system: m["system"] == true,
      layout: m["layout"]
    }
  end
end
