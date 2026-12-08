defmodule ConcreteRuntime.ReadershipTest do
  use ExUnit.Case, async: false

  alias ConcreteRuntime.TestKit

  setup do
    TestKit.put_fakes()
    {:ok, _} = start_supervised(TestKit.Store)
    TestKit.Store.reset()
    dir = TestKit.tmp_dir()
    Enum.each(TestKit.children(dir), &start_supervised!/1)
    on_exit(fn -> TestKit.clear_fakes() end)
    {:ok, genesis} = ConcreteRuntime.Workspaces.genesis(TestKit.helen_attrs())
    %{helen: genesis.principal.id}
  end

  test "a tighter reader sees both roots, and the looser root does not name the tighter one",
       %{helen: helen} do
    wide = "mldsa87:wide-reader"

    looser = %{
      "shared" => "the common paragraph",
      "sentence-17" => "bland seventeen",
      "sentence-18" => "bland eighteen"
    }

    tighter = %{
      "sentence-17" => "sensitive seventeen",
      "sentence-18" => "sensitive eighteen"
    }

    assert {:ok, pair} =
             ConcreteRuntime.Readership.overlay(helen, looser, tighter,
               looser_name: "report-looser",
               tighter_name: "report-tighter",
               looser_readers: [wide],
               tighter_readers: [helen]
             )

    assert {:ok, _} = ConcreteRuntime.InfoObjects.get(wide, pair.looser.did)
    assert {:error, :not_found} = ConcreteRuntime.InfoObjects.get(wide, pair.tighter.did)
    assert {:ok, _} = ConcreteRuntime.InfoObjects.get(helen, pair.tighter.did)
    assert {:ok, seen_looser} = ConcreteRuntime.InfoObjects.get(helen, pair.looser.did)
    assert seen_looser.prolly.key_name == "report-looser"
    assert seen_looser.prolly.sealed

    looser_rec = ConcreteRuntime.InfoObjects.snapshot(pair.looser.did)
    assert looser_rec.entries == []

    tighter_rec = ConcreteRuntime.InfoObjects.snapshot(pair.tighter.did)
    assert length(tighter_rec.entries) == 2

    Enum.each(tighter_rec.entries, fn entry ->
      assert length(entry.ends) == 2
      assert Enum.map(entry.ends, & &1.point.part_id) |> Enum.uniq() |> length() == 1
      refute Enum.any?(entry.ends, &(&1.point == nil))
    end)

    part_ids = Enum.map(tighter_rec.entries, fn entry -> hd(entry.ends).point.part_id end)
    assert Enum.sort(part_ids) == ["sentence-17", "sentence-18"]

    Enum.each(pair.links, fn link ->
      assert {:error, :not_found} = ConcreteRuntime.InfoObjects.get(wide, link.did)
      assert {:ok, _} = ConcreteRuntime.InfoObjects.get(helen, link.did)
    end)

    looser_key = ConcreteRuntime.KDag.key_for("report-looser")
    tighter_key = ConcreteRuntime.KDag.key_for("report-tighter")
    ipfs = TestKit.FakeIPFS

    assert {:ok, opened_looser} =
             ConcreteRuntime.Prolly.read(ipfs, seen_looser.prolly.root, looser_key)

    assert opened_looser == looser

    {:ok, seen_tighter} = ConcreteRuntime.InfoObjects.get(helen, pair.tighter.did)

    assert {:ok, opened_tighter} =
             ConcreteRuntime.Prolly.read(ipfs, seen_tighter.prolly.root, tighter_key)

    assert opened_tighter == tighter

    assert {:error, :kdag} =
             ConcreteRuntime.Prolly.read(ipfs, seen_tighter.prolly.root, looser_key)

    sentence =
      Enum.find(tighter_rec.entries, fn entry -> hd(entry.ends).point.part_id == "sentence-17" end)

    looser_end = Enum.find(sentence.ends, &(&1.did == pair.looser.did))
    assert looser_end.point.chunk == pair.looser_chunks["sentence-17"]
    tighter_end = Enum.find(sentence.ends, &(&1.did == pair.tighter.did))
    assert tighter_end.point.chunk == pair.tighter_chunks["sentence-17"]
  end
end
