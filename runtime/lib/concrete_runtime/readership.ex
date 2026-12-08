defmodule ConcreteRuntime.Readership do
  @moduledoc """
  One prolly root per readership (ADR 0017).

  The looser map is the whole document. The tighter map is only the parts
  that differ. Each of those parts gets a Wendy-link whose ends are points,
  and the background entry is written on the tighter object only. A tighter
  reader is placed on the looser read list as well as the tighter one.
  A passage is one link per part.

  Each root is sealed under its own K_DAG, derived from the readership name.
  """

  def overlay(actor_id, looser_parts, tighter_parts, opts \\ [])
      when is_binary(actor_id) and is_map(looser_parts) and is_map(tighter_parts) and
             is_list(opts) do
    looser_name = Keyword.get(opts, :looser_name, "looser")
    tighter_name = Keyword.get(opts, :tighter_name, "tighter")
    wide = Enum.map(Keyword.get(opts, :looser_readers, []), &to_string/1)
    tight = Enum.map(Keyword.get(opts, :tighter_readers, []), &to_string/1)
    ipfs = Application.get_env(:concrete_runtime, :ipfs, ConcreteRuntime.IPFS)

    with :ok <- subset?(tighter_parts, looser_parts),
         {:ok, looser_tree} <-
           ConcreteRuntime.Prolly.store(ipfs, looser_parts,
             key: ConcreteRuntime.KDag.key_for(looser_name)
           ),
         {:ok, tighter_tree} <-
           ConcreteRuntime.Prolly.store(ipfs, tighter_parts,
             key: ConcreteRuntime.KDag.key_for(tighter_name)
           ),
         {:ok, looser} <-
           ConcreteRuntime.InfoObjects.create(actor_id, "",
             prolly: spec(looser_tree.root, looser_name),
             read_list: Enum.uniq(wide ++ tight)
           ),
         {:ok, tighter} <-
           ConcreteRuntime.InfoObjects.create(actor_id, "",
             prolly: spec(tighter_tree.root, tighter_name),
             read_list: tight
           ),
         {:ok, links} <-
           link_parts(actor_id, tighter, looser, tighter_parts, tighter_tree, looser_tree) do
      {:ok,
       %{
         looser: looser,
         tighter: tighter,
         links: links,
         looser_chunks: looser_tree.chunks,
         tighter_chunks: tighter_tree.chunks
       }}
    end
  end

  defp subset?(tighter, looser) do
    looser_ids = MapSet.new(Map.keys(looser), &to_string/1)

    missing =
      tighter
      |> Map.keys()
      |> Enum.map(&to_string/1)
      |> Enum.reject(&MapSet.member?(looser_ids, &1))

    if missing == [], do: :ok, else: {:error, {:part_missing, missing}}
  end

  defp spec(root, name), do: %{root: root, sealed: true, key_name: name}

  defp link_parts(actor_id, tighter, looser, tighter_parts, tighter_tree, looser_tree) do
    Enum.reduce_while(Map.keys(tighter_parts), {:ok, []}, fn id, {:ok, acc} ->
      id = to_string(id)

      points = %{
        tighter.did => %{part_id: id, chunk: tighter_tree.chunks[id]},
        looser.did => %{part_id: id, chunk: looser_tree.chunks[id]}
      }

      case ConcreteRuntime.WendyLinks.relate(actor_id, tighter.did, looser.did,
             background: :left,
             points: points
           ) do
        {:ok, link} -> {:cont, {:ok, acc ++ [link]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end
end
