defmodule ConcreteRuntime.AccessEntries do
  @moduledoc """
  Non-empty read and write entries on an information commit (ADR 0011).

  An entry is a principal, a `list` DID (resolved to that data object's live
  head at check time), or the marker `everyone` (this Circle of Trust's D1,
  read live). The check passes if any entry matches. Helen's bootstrap
  **any** capability is applied by the caller, not by this module.
  """

  def from_principals(ids) when is_list(ids) do
    ids
    |> Enum.filter(&is_binary/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.map(&%{kind: :principal, id: &1})
  end

  def with_creator(entries, principal_id) when is_binary(principal_id) do
    [%{kind: :principal, id: principal_id} | List.wrap(entries)]
    |> Enum.uniq()
  end

  def everyone, do: %{kind: :marker, id: "everyone"}

  def ensure_non_empty([]), do: {:error, :empty_access}
  def ensure_non_empty(entries) when is_list(entries), do: {:ok, entries}

  def allows?(entries, actor_id) when is_list(entries) and is_binary(actor_id) do
    Enum.any?(entries, &entry_allows?(&1, actor_id))
  end

  def principal_ids(entries) when is_list(entries) do
    Enum.flat_map(entries, fn
      %{kind: :principal, id: id} -> [id]
      _ -> []
    end)
  end

  def projection(entries) when is_list(entries) do
    Enum.map(entries, fn
      %{kind: :principal, id: id} -> id
      %{kind: :marker, id: id} -> id
      %{kind: :list, did: did} -> "list:" <> did
    end)
  end

  def dump(entries) when is_list(entries) do
    Enum.map(entries, fn
      %{kind: :principal, id: id} -> %{"kind" => "principal", "id" => id}
      %{kind: :marker, id: id} -> %{"kind" => "marker", "id" => id}
      %{kind: :list, did: did} -> %{"kind" => "list", "did" => did}
    end)
  end

  def load(entries) when is_list(entries) do
    Enum.flat_map(entries, fn
      %{"kind" => "principal", "id" => id} when is_binary(id) ->
        [%{kind: :principal, id: id}]

      %{"kind" => "marker", "id" => id} when is_binary(id) ->
        [%{kind: :marker, id: id}]

      %{"kind" => "list", "did" => did} when is_binary(did) ->
        [%{kind: :list, did: did}]

      _ ->
        []
    end)
  end

  def validate(entries) when is_list(entries) do
    Enum.reduce_while(entries, :ok, fn entry, :ok ->
      case validate_one(entry) do
        :ok -> {:cont, :ok}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  defp validate_one(%{kind: :list, did: did}) do
    case ConcreteRuntime.DataObjects.user_list_payload(did) do
      {:ok, [_ | _]} -> :ok
      {:ok, []} -> {:error, {:list_empty, did}}
      _ -> {:error, {:list_unreadable, did}}
    end
  end

  defp validate_one(%{kind: :marker, id: "everyone"}), do: :ok
  defp validate_one(%{kind: :marker, id: id}), do: {:error, {:unknown_marker, id}}
  defp validate_one(%{kind: :principal, id: "mldsa87:" <> _}), do: :ok
  defp validate_one(%{kind: :principal, id: id}), do: {:error, {:bad_principal, id}}
  defp validate_one(_), do: {:error, :bad_access_entry}

  defp entry_allows?(%{kind: :principal, id: id}, actor_id), do: id == actor_id

  defp entry_allows?(%{kind: :marker, id: "everyone"}, actor_id) do
    actor_id in ConcreteRuntime.DataObjects.d1_pubkeys()
  end

  defp entry_allows?(%{kind: :list, did: did}, actor_id) do
    case ConcreteRuntime.DataObjects.user_list_payload(did) do
      {:ok, ids} -> actor_id in ids
      _ -> false
    end
  end

  defp entry_allows?(_, _), do: false
end
