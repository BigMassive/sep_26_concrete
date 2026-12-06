defmodule ConcreteRuntime.CotRoot do
  @moduledoc """
  The one chain object that holds G (ADR 0013).

  The harness files `cot_root_pkg_id.txt` and `cot_root_object_id.txt` say
  where that object lives. They are not a copy of G. A second `set_g` fails
  on the chain. When Identity is not configured this module stays quiet so
  the lab-DID tests keep their local flag.
  """

  @obj_file ["lab", "data", "iota", "cot_root_object_id.txt"]

  def allow_genesis? do
    case Application.get_env(:concrete_runtime, :cot_root) do
      mod when is_atom(mod) and not is_nil(mod) -> mod.allow_genesis?()
      _ -> real_allow()
    end
  end

  def commit(identity_object_id) do
    case Application.get_env(:concrete_runtime, :cot_root) do
      mod when is_atom(mod) and not is_nil(mod) -> mod.commit(identity_object_id)
      _ -> real_commit(identity_object_id)
    end
  end

  def read do
    case Application.get_env(:concrete_runtime, :cot_root) do
      mod when is_atom(mod) and not is_nil(mod) ->
        if function_exported?(mod, :read, 0), do: mod.read(), else: :unconfigured

      _ ->
        real_read()
    end
  end

  defp real_allow do
    case real_read() do
      :unconfigured -> :unconfigured
      {:ok, %{filled: true}} -> {:error, :genesis_replay}
      {:ok, %{filled: false}} -> :ok
      {:error, _} = err -> err
    end
  end

  defp real_commit(identity_object_id) do
    case real_read() do
      :unconfigured ->
        :ok

      {:ok, %{filled: true}} ->
        {:error, :genesis_replay}

      {:ok, %{filled: false}} ->
        case object_id(identity_object_id) do
          nil ->
            {:error, :missing_identity_object}

          id ->
            script = Path.join(repo_root(), "scripts/cot-root.sh")

            case System.cmd("bash", [script, "set", id],
                   stderr_to_stdout: true,
                   cd: repo_root()
                 ) do
              {_, 0} -> :ok
              {out, _} -> {:error, {:cot_root_set_failed, String.trim(out)}}
            end
        end

      {:error, _} = err ->
        err
    end
  end

  defp real_read do
    cond do
      not identity_configured?() ->
        :unconfigured

      is_nil(root_object_id()) ->
        {:error, :cot_root_unpublished}

      true ->
        case ConcreteRuntime.Iota.get_object(root_object_id()) do
          {:ok, obj} -> {:ok, parse(obj)}
          {:error, reason} -> {:error, {:cot_root_read_failed, reason}}
        end
    end
  end

  defp parse(obj) do
    fields =
      obj
      |> get_in(["content", "fields"]) ||
        get_in(obj, ["data", "content", "fields"]) ||
        %{}

    g = option_id(fields["g"])

    %{
      filled: is_binary(g) and g != "",
      identity_object_id: g,
      g_did: g_did(g)
    }
  end

  defp option_id(nil), do: nil
  defp option_id(%{"vec" => []}), do: nil
  defp option_id(%{"vec" => [id]}), do: id
  defp option_id(%{"None" => _}), do: nil
  defp option_id(%{"Some" => id}) when is_binary(id), do: id
  defp option_id(id) when is_binary(id) and id != "", do: id
  defp option_id(_), do: nil

  defp g_did(nil), do: nil

  defp g_did(id) do
    case ConcreteRuntime.Iota.chain_identifier() do
      {:ok, chain} when is_binary(chain) -> "did:iota:#{chain}:#{id}"
      _ -> nil
    end
  end

  defp object_id("did:iota:" <> rest) do
    case String.split(rest, ":") do
      [_chain, id] -> id
      _ -> nil
    end
  end

  defp object_id("0x" <> _ = id), do: id
  defp object_id(id) when is_binary(id) and id != "", do: id
  defp object_id(_), do: nil

  defp identity_configured? do
    mod = Application.get_env(:concrete_runtime, :iota_identity, ConcreteRuntime.IotaIdentity)

    Code.ensure_loaded?(mod) and function_exported?(mod, :configured?, 0) and
      mod.configured?()
  end

  defp root_object_id do
    case File.read(Path.join([repo_root() | @obj_file])) do
      {:ok, body} ->
        id = String.trim(body)
        if id == "", do: nil, else: id

      _ ->
        nil
    end
  end

  defp repo_root do
    Path.expand("../../..", __DIR__)
  end
end
