defmodule ConcreteRuntime.Progress do
  @moduledoc false

  # Publish progress for the console. Not the Workspaces server: a poll during
  # genesis must not wait on the call that is doing the work.
  use Agent

  def start_link(_opts \\ []) do
    Agent.start_link(fn -> idle() end, name: __MODULE__)
  end

  def get do
    if Process.whereis(__MODULE__), do: Agent.get(__MODULE__, & &1), else: idle()
  end

  def begin_work(scope) when is_binary(scope) do
    put(%{busy: true, scope: scope, label: "Starting", done: 0})
  end

  def note(label) when is_binary(label) do
    current = get()

    put(%{
      busy: true,
      scope: current.scope,
      label: label,
      done: current.done + 1
    })
  end

  def finish do
    current = get()
    put(%{current | busy: false})
  end

  defp put(state) do
    if Process.whereis(__MODULE__), do: Agent.update(__MODULE__, fn _ -> state end)
    :ok
  end

  defp idle, do: %{busy: false, scope: "", label: "", done: 0}
end
