defmodule ConcreteRuntime.EnactSignature do
  @moduledoc """
  Signature over a request that starts a workspace (ADR 0016).

  The bytes are the principal, the workspace, and a nonce. The nonce stops a
  copied signature being sent again. Binding the nonce to a session is
  provisional and is to be revisited.
  """

  def message(principal_id, workspace_id, nonce)
      when is_binary(principal_id) and is_binary(workspace_id) and is_binary(nonce) do
    principal_id <> "\n" <> workspace_id <> "\n" <> nonce
  end

  def verify?(principal_id, workspace_id, nonce, signature)
      when is_binary(principal_id) and is_binary(workspace_id) and is_binary(nonce) and
             is_binary(signature) do
    signer().verify?(principal_id, message(principal_id, workspace_id, nonce), signature)
  end

  def verify?(_, _, _, _), do: false

  def sign(principal_id, workspace_id, nonce, secret) do
    sign_bytes(principal_id, message(principal_id, workspace_id, nonce), secret)
  end

  def sign_bytes(principal_id, message, secret) do
    signer().sign(principal_id, message, secret)
  end

  defp signer do
    Application.get_env(:concrete_runtime, :enact_signer, ConcreteRuntime.SidecarEnactSigner)
  end
end

defmodule ConcreteRuntime.TestEnactSigner do
  @moduledoc false

  def sign(principal_id, message, _secret) do
    "test:" <> principal_id <> ":" <> message
  end

  def verify?(principal_id, message, signature) do
    signature == sign(principal_id, message, nil)
  end
end

defmodule ConcreteRuntime.SidecarEnactSigner do
  @moduledoc false

  def sign(_principal_id, message, secret) when is_binary(secret) do
    case System.cmd(
           script(),
           ["sign", "--seed-hex", secret, "--message-b64", Base.encode64(message)],
           stderr_to_stdout: true
         ) do
      {out, 0} ->
        case Jason.decode(out) do
          {:ok, %{"signature" => sig}} when is_binary(sig) -> sig
          _ -> ""
        end

      _ ->
        ""
    end
  end

  def sign(_, _, _), do: ""

  def verify?(principal_id, message, signature) do
    case System.cmd(
           script(),
           [
             "verify",
             "--public-key",
             principal_id,
             "--message-b64",
             Base.encode64(message),
             "--signature-b64",
             signature
           ],
           stderr_to_stdout: true
         ) do
      {out, 0} ->
        match?({:ok, %{"ok" => true}}, Jason.decode(out))

      _ ->
        false
    end
  end

  defp script do
    Path.expand("../../../scripts/user-identity.py", __DIR__)
  end
end
