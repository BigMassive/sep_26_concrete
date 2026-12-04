defmodule ConcreteRuntime.ServerCall do
  @moduledoc false

  # A timed-out GenServer.call from inside Workspaces stops that server and
  # drops the HTTP request. Catch the exit and return an error instead.
  @timeout 120_000

  def call(server, message, timeout \\ @timeout) do
    try do
      GenServer.call(server, message, timeout)
    catch
      :exit, reason -> {:error, {:unavailable, reason}}
    end
  end
end
