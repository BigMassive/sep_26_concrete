defmodule ConcreteRuntime.IpldPatch do
  @moduledoc """
  One edit of one document (ADR 0017).

  The operations are add, remove, replace, move, copy, and test, in order.
  One failure drops the whole patch. The caller keeps the previous document.
  Two patches are not required to commute, and this module does not write
  a commit. The parent chain stays the history.
  """

  def apply(doc, ops) when is_map(doc) and is_list(ops) do
    Enum.reduce_while(ops, {:ok, doc}, fn op, {:ok, current} ->
      case step(current, op) do
        {:ok, next} -> {:cont, {:ok, next}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  def apply(_doc, _ops), do: {:error, :patch}

  defp step(doc, %{"op" => "add", "path" => path, "value" => value}),
    do: write(doc, segments(path), value, :add)

  defp step(doc, %{"op" => "remove", "path" => path}),
    do: remove(doc, segments(path))

  defp step(doc, %{"op" => "replace", "path" => path, "value" => value}),
    do: write(doc, segments(path), value, :replace)

  defp step(doc, %{"op" => "move", "path" => path, "from" => from}) do
    with {:ok, value} <- ConcreteRuntime.Selector.resolve(doc, from),
         {:ok, removed} <- remove(doc, segments(from)) do
      write(removed, segments(path), value, :add)
    end
  end

  defp step(doc, %{"op" => "copy", "path" => path, "from" => from}) do
    with {:ok, value} <- ConcreteRuntime.Selector.resolve(doc, from) do
      write(doc, segments(path), value, :add)
    end
  end

  defp step(doc, %{"op" => "test", "path" => path, "value" => value}) do
    case ConcreteRuntime.Selector.resolve(doc, path) do
      {:ok, ^value} -> {:ok, doc}
      {:ok, _} -> {:error, :patch_test}
      {:error, _} = err -> err
    end
  end

  defp step(_doc, _op), do: {:error, :patch}

  defp segments(path) when is_binary(path) do
    path
    |> String.trim_leading("/")
    |> String.split("/", trim: true)
  end

  defp write(_doc, [], _value, _mode), do: {:error, :patch}

  defp write(doc, [key], value, :add) when is_map(doc), do: {:ok, Map.put(doc, key, value)}

  defp write(doc, [key], value, :replace) when is_map(doc) do
    if Map.has_key?(doc, key), do: {:ok, Map.put(doc, key, value)}, else: {:error, :patch}
  end

  defp write(doc, [key | rest], value, mode) when is_map(doc) do
    case Map.get(doc, key) do
      nil ->
        {:error, :patch}

      child ->
        with {:ok, next} <- write(child, rest, value, mode) do
          {:ok, Map.put(doc, key, next)}
        end
    end
  end

  defp write(doc, [segment | rest], value, mode) when is_list(doc) do
    with {:ok, index} <- index_of(segment, doc),
         {:ok, next} <- write(Enum.at(doc, index), rest, value, mode) do
      {:ok, List.replace_at(doc, index, next)}
    end
  end

  defp write(_doc, _segments, _value, _mode), do: {:error, :patch}

  defp remove(_doc, []), do: {:error, :patch}

  defp remove(doc, [key]) when is_map(doc) do
    if Map.has_key?(doc, key), do: {:ok, Map.delete(doc, key)}, else: {:error, :patch}
  end

  defp remove(doc, [key | rest]) when is_map(doc) do
    case Map.get(doc, key) do
      nil ->
        {:error, :patch}

      child ->
        with {:ok, next} <- remove(child, rest) do
          {:ok, Map.put(doc, key, next)}
        end
    end
  end

  defp remove(doc, [segment]) when is_list(doc) do
    with {:ok, index} <- index_of(segment, doc) do
      {:ok, List.delete_at(doc, index)}
    end
  end

  defp remove(doc, [segment | rest]) when is_list(doc) do
    with {:ok, index} <- index_of(segment, doc),
         {:ok, next} <- remove(Enum.at(doc, index), rest) do
      {:ok, List.replace_at(doc, index, next)}
    end
  end

  defp remove(_doc, _segments), do: {:error, :patch}

  defp index_of(segment, list) do
    case Integer.parse(segment) do
      {index, ""} when index >= 0 and index < length(list) -> {:ok, index}
      _ -> {:error, :patch}
    end
  end
end
