defmodule ConcreteRuntime.Prolly do
  @moduledoc """
  Ordered map of part id to bytes, stored as content-addressed nodes under
  a commit (ADR 0017).

  A new leaf starts at a part id whose hash says so, and also after four
  entries. The boundary comes from the part id, so two maps that share a
  run of parts share that leaf's CID. Four and the boundary bit are lab
  parameters. Another ordered map can replace this module.

  With a key, each chunk and each node is sealed under that object's K_DAG.
  The content blob that points at the root stays outside the ciphertext.
  """

  @max_leaf 4

  def store(ipfs, parts, opts \\ []) when is_map(parts) and is_list(opts) do
    key = Keyword.get(opts, :key)

    stored =
      parts
      |> Enum.map(fn {id, bytes} -> {to_string(id), bytes} end)
      |> Enum.sort_by(&elem(&1, 0))
      |> store_chunks(ipfs, key)

    case stored do
      {:ok, entries} ->
        groups = group_entries(entries)

        with {:ok, root} <- write_level(ipfs, key, groups) do
          {:ok, %{root: root, chunks: Map.new(entries, &{&1.part_id, &1.chunk})}}
        end

      {:error, _} = err ->
        err
    end
  end

  def read(ipfs, root, key \\ nil) when is_binary(root) do
    with {:ok, node} <- open_node(ipfs, root, key) do
      collect(ipfs, key, node, %{})
    end
  end

  @doc """
  Part ids in leaf order, split where a new leaf starts. Tests use this
  to show a shared run keeps its boundary.
  """
  def group_ids(ids) when is_list(ids) do
    ids
    |> Enum.map(&to_string/1)
    |> Enum.sort()
    |> Enum.map(&%{part_id: &1, chunk: ""})
    |> group_entries()
    |> Enum.map(fn group -> Enum.map(group, & &1.part_id) end)
  end

  defp store_chunks(pairs, ipfs, key) do
    Enum.reduce_while(pairs, {:ok, []}, fn {id, bytes}, {:ok, acc} ->
      body = %{"type" => "ConcretePartBytes", "bytes" => Base.encode64(bytes)}

      case put_node(ipfs, key, body) do
        {:ok, cid} -> {:cont, {:ok, acc ++ [%{part_id: id, chunk: cid}]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp group_entries([]), do: []

  defp group_entries([first | rest]) do
    {done, current} =
      Enum.reduce(rest, {[], [first]}, fn entry, {done, current} ->
        if current != [] and (length(current) >= @max_leaf or boundary?(entry.part_id)) do
          {done ++ [current], [entry]}
        else
          {done, current ++ [entry]}
        end
      end)

    done ++ [current]
  end

  defp boundary?(part_id) do
    <<byte, _::binary>> = :crypto.hash(:sha256, part_id)
    rem(byte, 4) == 0
  end

  defp write_level(ipfs, key, [group]) do
    put_node(ipfs, key, leaf_node(group))
  end

  defp write_level(ipfs, key, groups) do
    with {:ok, children} <- write_children(ipfs, key, groups, []) do
      put_node(ipfs, key, %{
        "type" => "ConcreteProllyNode",
        "kind" => "branch",
        "children" => children
      })
    end
  end

  defp write_children(_ipfs, _key, [], acc), do: {:ok, acc}

  defp write_children(ipfs, key, [group | rest], acc) do
    case put_node(ipfs, key, leaf_node(group)) do
      {:ok, cid} ->
        child = %{"part_id" => hd(group).part_id, "child" => cid}
        write_children(ipfs, key, rest, acc ++ [child])

      {:error, _} = err ->
        err
    end
  end

  defp leaf_node(group) do
    %{
      "type" => "ConcreteProllyNode",
      "kind" => "leaf",
      "entries" =>
        Enum.map(group, fn entry ->
          %{"part_id" => entry.part_id, "chunk" => entry.chunk}
        end)
    }
  end

  defp put_node(ipfs, nil, map), do: ipfs.add_json(map)

  defp put_node(ipfs, key, map) do
    ipfs.add_json(ConcreteRuntime.KDag.seal(key, Jason.encode!(map)))
  end

  defp open_node(ipfs, cid, key) do
    with {:ok, blob} <- ipfs.cat_json(cid) do
      open_map(key, blob)
    end
  end

  defp open_map(_key, %{"type" => "ConcreteProllyNode"} = node), do: {:ok, node}
  defp open_map(_key, %{"type" => "ConcretePartBytes"} = node), do: {:ok, node}

  defp open_map(nil, %{"type" => "ConcreteSealedChunk"}), do: {:error, :kdag_required}

  defp open_map(key, %{"type" => "ConcreteSealedChunk"} = blob) do
    with {:ok, json} <- ConcreteRuntime.KDag.open(key, blob),
         {:ok, map} <- Jason.decode(json) do
      {:ok, map}
    end
  end

  defp open_map(_key, other), do: {:error, {:prolly_node, other}}

  defp collect(ipfs, key, %{"kind" => "leaf", "entries" => entries}, acc) do
    Enum.reduce_while(entries, {:ok, acc}, fn entry, {:ok, acc} ->
      case read_chunk(ipfs, key, entry["chunk"]) do
        {:ok, bytes} -> {:cont, {:ok, Map.put(acc, entry["part_id"], bytes)}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp collect(ipfs, key, %{"kind" => "branch", "children" => children}, acc) do
    Enum.reduce_while(children, {:ok, acc}, fn child, {:ok, acc} ->
      with {:ok, node} <- open_node(ipfs, child["child"], key),
           {:ok, more} <- collect(ipfs, key, node, acc) do
        {:cont, {:ok, more}}
      else
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp collect(_ipfs, _key, other, _acc), do: {:error, {:prolly_shape, other}}

  defp read_chunk(ipfs, key, cid) do
    with {:ok, blob} <- open_node(ipfs, cid, key) do
      case blob do
        %{"type" => "ConcretePartBytes", "bytes" => encoded} when is_binary(encoded) ->
          case Base.decode64(encoded) do
            {:ok, bytes} -> {:ok, bytes}
            :error -> {:error, :prolly_chunk}
          end

        _ ->
          {:error, :prolly_chunk}
      end
    end
  end
end
