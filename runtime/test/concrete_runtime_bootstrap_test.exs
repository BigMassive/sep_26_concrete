defmodule ConcreteRuntime.BootstrapTest do
  use ExUnit.Case, async: false

  alias ConcreteRuntime.TestKit

  defmodule ChainRefuses do
    def allow_genesis?, do: {:error, :genesis_replay}
    def commit(_), do: {:error, :genesis_replay}
  end

  setup do
    TestKit.put_fakes()
    {:ok, _} = start_supervised(TestKit.Store)
    TestKit.Store.reset()

    dir = TestKit.tmp_dir()
    Enum.each(TestKit.children(dir), &start_supervised!/1)

    on_exit(fn -> TestKit.clear_fakes() end)
    %{dir: dir}
  end

  test "W0 layout previews genesis writes, processes, and locked wires" do
    layout = ConcreteRuntime.Workspaces.w0_layout()
    by_id = Map.new(layout["nodes"], &{&1["id"], &1})

    assert by_id["run"]["type"] == "commit"
    assert length(by_id["run"]["ports"]) == 5
    assert by_id["populate"]["type"] == "populate"
    assert by_id["prompt"]["type"] == "note"
    refute Map.has_key?(by_id, "pt_username")
    refute Map.has_key?(by_id, "pt_pubkey")
    assert by_id["d2"]["type"] == "data"
    assert by_id["d2"]["subtitle"] =~ "will write"
    assert by_id["g"]["type"] == "info"
    assert by_id["vault"]["type"] == "process"
    assert by_id["identity"]["type"] == "process"
    assert by_id["d2"]["y"] - by_id["d1"]["y"] >= 180
    assert ["populate", "username"] in layout["wires"]

    assert %{
             "from" => "username",
             "from_port" => 0,
             "to" => "run",
             "to_port" => 0
           } in layout["wires"]

    assert %{
             "from" => "run",
             "from_port" => 1,
             "to" => "d1",
             "to_port" => 0
           } in layout["wires"]

    assert %{
             "from" => "run",
             "from_port" => 2,
             "to" => "vault",
             "to_port" => 0
           } in layout["wires"]

    assert %{
             "from" => "run",
             "from_port" => 3,
             "to" => "d4",
             "to_port" => 0
           } in layout["wires"]

    assert %{
             "from" => "run",
             "from_port" => 4,
             "to" => "identity",
             "to_port" => 0
           } in layout["wires"]

    refute Enum.any?(layout["wires"], &("prompt" in List.wrap(&1)))
  end

  test "W1 layout previews D1/D3/D4/D5/G and uses a combined commit block" do
    layout = ConcreteRuntime.Workspaces.w1_layout()
    by_id = Map.new(layout["nodes"], &{&1["id"], &1})

    assert by_id["run"]["type"] == "commit"
    assert by_id["populate"]["type"] == "populate"
    assert by_id["d1"]["type"] == "data"
    assert by_id["d5"]["subtitle"] =~ "will write"
    assert by_id["g"]["type"] == "info"
    refute Map.has_key?(by_id, "d2")
  end

  test "W2 layout previews the new info object and D5 auto-link" do
    layout = ConcreteRuntime.Workspaces.w2_layout()
    by_id = Map.new(layout["nodes"], &{&1["id"], &1})

    assert by_id["run"]["type"] == "commit"
    assert by_id["access"]["type"] == "people_picker"
    assert by_id["access"]["input_label"] == "input"
    assert by_id["d3"]["type"] == "data"
    assert by_id["d3"]["subtitle"] =~ "source"
    assert by_id["temporary"]["subtitle"] =~ "not well designed"
    assert by_id["picker"]["type"] == "link_picker"
    assert by_id["links"]["type"] == "link_list"
    refute Map.has_key?(by_id, "link")
    refute Map.has_key?(by_id, "readers")
    refute Map.has_key?(by_id, "writers")
    assert by_id["info"]["type"] == "info"
    assert by_id["d5"]["type"] == "data"
    assert by_id["d5"]["subtitle"] =~ "will link"

    assert %{"from" => "picker", "from_port" => 0, "to" => "links", "to_port" => 0} in layout[
             "wires"
           ]

    assert %{"from" => "links", "from_port" => 0, "to" => "run", "to_port" => 3} in layout[
             "wires"
           ]

    assert %{"from" => "run", "from_port" => 4, "to" => "d5", "to_port" => 0} in layout["wires"]
  end

  test "read/write picker takes whatever name list is wired in" do
    layout = %{
      "nodes" => [
        %{
          "id" => "roster",
          "names" => ["Pat", %{"username" => "Jo", "public_key" => "pk-jo"}]
        },
        %{"id" => "access", "type" => "people_picker", "input_label" => "input"}
      ],
      "wires" => [
        %{"from" => "roster", "from_port" => 0, "to" => "access", "to_port" => 0}
      ]
    }

    assert ConcreteRuntime.Workspaces.picker_people(layout, "pk-jo") == [
             %{"username" => "Pat", "public_key" => "", "self" => false},
             %{"username" => "Jo", "public_key" => "pk-jo", "self" => true}
           ]
  end

  test "W2 feeds one D3 node into the picker, and read/write lists into commit" do
    assert {:ok, _} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    helen = ConcreteRuntime.Bootstrap.status().king.id
    assert {:ok, ws} = ConcreteRuntime.Workspaces.get(helen, "w2")
    by_id = Map.new(ws.layout["nodes"], &{&1["id"], &1})

    assert by_id["d3"]["title"] == "D3"
    refute Map.has_key?(by_id, "person-0")

    assert by_id["d3"]["names"] == [
             %{"username" => "Helen", "public_key" => helen}
           ]

    assert by_id["access"]["input_label"] == "input"

    assert by_id["access"]["people"] == [
             %{"username" => "Helen", "public_key" => helen, "self" => true}
           ]

    into_access = Enum.filter(ws.layout["wires"], &(&1["to"] == "access"))
    assert into_access == [%{"from" => "d3", "from_port" => 0, "to" => "access", "to_port" => 0}]

    assert %{"from" => "access", "from_port" => 0, "to" => "run", "to_port" => 1} in ws.layout[
             "wires"
           ]

    assert %{"from" => "access", "from_port" => 1, "to" => "run", "to_port" => 2} in ws.layout[
             "wires"
           ]
  end

  test "first boot is an empty CoT — no auto-King" do
    status = ConcreteRuntime.Bootstrap.status()
    assert status.node_id == "node-1"
    assert status.king == nil
    assert status.genesis_complete == false
    assert status.principals == []

    assert {:error, :capability_denied} =
             ConcreteRuntime.Bootstrap.authorize("mldsa87:anyone", "mutate")
  end

  test "genesis rejects a PIN that is not five digits" do
    bad = Map.put(TestKit.helen_attrs(), :pin, "12")
    assert {:error, :pin_invalid} = ConcreteRuntime.Workspaces.genesis(bad)
    letters = Map.put(TestKit.helen_attrs(), :pin, "abcde")
    assert {:error, :pin_invalid} = ConcreteRuntime.Workspaces.genesis(letters)
  end

  test "genesis mints bootstrap cap to Helen and writes this EK on D2" do
    assert {:ok, result} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    assert result.principal.display_name == "Helen"
    assert result.principal.id == "mldsa87:helen-test-pk"
    assert result.ek_public_key =~ "ek:node-1:"

    status = ConcreteRuntime.Bootstrap.status()
    assert status.king.id == "mldsa87:helen-test-pk"
    assert status.bootstrap_capability.holder_principal_id == status.king.id
    assert {:ok, :allowed, _} = ConcreteRuntime.Bootstrap.authorize(status.king.id, "mutate")

    d2 = ConcreteRuntime.DataObjects.record(result.d2_did)
    assert result.ek_public_key in ConcreteRuntime.Directories.endorsement_keys(d2)
    assert ConcreteRuntime.Vault.usable?(status.king.id)
  end

  test "a filled chain root refuses genesis even after zeroise" do
    Application.put_env(:concrete_runtime, :cot_root, ChainRefuses)

    assert {:error, :genesis_replay} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    assert :ok = ConcreteRuntime.Workspaces.zeroise()
    assert {:error, :genesis_replay} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
  end

  test "replay genesis fails unless zeroise" do
    assert {:ok, _} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    assert {:error, :genesis_replay} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())

    assert :ok = ConcreteRuntime.Workspaces.zeroise()
    assert {:ok, again} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    assert again.principal.display_name == "Helen"
  end

  test "state persists across process restart", %{dir: dir} do
    assert {:ok, _} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    king_id = ConcreteRuntime.Bootstrap.status().king.id

    stop_supervised!(ConcreteRuntime.Bootstrap)
    start_supervised!({ConcreteRuntime.Bootstrap, data_dir: dir})

    status2 = ConcreteRuntime.Bootstrap.status()
    assert status2.king.id == king_id
    assert status2.genesis_complete
    assert {:ok, :allowed, _} = ConcreteRuntime.Bootstrap.authorize(king_id, "mutate")
  end

  test "identity process does not start on boot when the node is powered off", %{dir: dir} do
    assert {:ok, _} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    assert ConcreteRuntime.IdentityProcess.running?()

    assert :ok = ConcreteRuntime.Lab.set_powered(false)
    refute ConcreteRuntime.IdentityProcess.running?()

    stop_supervised!(ConcreteRuntime.Workspaces)
    stop_supervised!(ConcreteRuntime.Bootstrap)
    stop_supervised!(ConcreteRuntime.Lab)

    start_supervised!({ConcreteRuntime.Lab, data_dir: dir})
    start_supervised!({ConcreteRuntime.Bootstrap, data_dir: dir})
    start_supervised!({ConcreteRuntime.Workspaces, data_dir: dir})

    refute ConcreteRuntime.Lab.powered?()
    assert ConcreteRuntime.Bootstrap.genesis_complete?()
    refute ConcreteRuntime.IdentityProcess.running?()

    assert :ok = ConcreteRuntime.Lab.set_powered(true)
    assert ConcreteRuntime.IdentityProcess.running?()
  end
end
