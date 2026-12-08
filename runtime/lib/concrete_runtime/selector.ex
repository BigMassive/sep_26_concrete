defmodule ConcreteRuntime.Selector do
  @moduledoc """
  Walk one node of an IPLD-shaped map or list (ADR 0017).

  A point's path is this walk: one field, or one list index, repeated.
  It matches one node. A range is a later selector. This is not Graphsync.
  """

  def resolve(data, path) when is_binary(path) do
    segments =
      path
      |> String.trim_leading("/")
      |> String.split("/", trim: true)

    walk(data, segments)
  end

  defp walk(data, []), do: {:ok, data}

  defp walk(data, [segment | rest]) when is_map(data) do
    case Map.get(data, segment) do
      nil -> {:error, {:missing, segment}}
      child -> walk(child, rest)
    end
  end

  defp walk(data, [segment | rest]) when is_list(data) do
    case Integer.parse(segment) do
      {index, ""} when index >= 0 ->
        case Enum.at(data, index) do
          nil -> {:error, {:missing, segment}}
          child -> walk(child, rest)
        end

      _ ->
        {:error, {:missing, segment}}
    end
  end

  defp walk(_data, [segment | _]), do: {:error, {:missing, segment}}
end
