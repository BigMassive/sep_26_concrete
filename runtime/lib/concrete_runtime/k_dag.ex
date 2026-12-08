defmodule ConcreteRuntime.KDag do
  @moduledoc """
  One symmetric key for the IPFS DAG of one named object (ADR 0017).

  The lab derives the key from the object's name. A later ceremony derives
  it from the DID. The IV is an HMAC of the plaintext under that key, so
  the same bytes under the same key are the same ciphertext and the same
  CID. That determinism is the lab stand-in. ADR 0017 leaves it open.
  A different name is a different key, and structural sharing stops there.
  """

  @aad "kdag"

  def key_for(name) when is_binary(name) do
    :crypto.hash(:sha256, "concrete-kdag:" <> name)
  end

  def seal(key, plaintext) when byte_size(key) == 32 and is_binary(plaintext) do
    iv = iv_for(key, plaintext)
    {cipher, tag} = :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, plaintext, @aad, true)

    %{
      "type" => "ConcreteSealedChunk",
      "iv" => Base.encode64(iv),
      "ciphertext" => Base.encode64(cipher <> tag)
    }
  end

  def open(key, %{"type" => "ConcreteSealedChunk", "iv" => iv, "ciphertext" => cipher})
      when byte_size(key) == 32 and is_binary(iv) and is_binary(cipher) do
    with {:ok, iv} <- Base.decode64(iv),
         {:ok, packed} <- Base.decode64(cipher),
         {:ok, plain} <- unseal(key, iv, packed) do
      {:ok, plain}
    else
      :error -> {:error, :kdag}
      _ -> {:error, :kdag}
    end
  end

  def open(_key, _blob), do: {:error, :kdag}

  defp unseal(key, iv, packed) when byte_size(packed) > 16 do
    size = byte_size(packed) - 16
    cipher = binary_part(packed, 0, size)
    tag = binary_part(packed, size, 16)

    case :crypto.crypto_one_time_aead(:aes_256_gcm, key, iv, cipher, @aad, tag, false) do
      plain when is_binary(plain) -> {:ok, plain}
      :error -> {:error, :kdag}
    end
  end

  defp unseal(_key, _iv, _packed), do: {:error, :kdag}

  defp iv_for(key, plaintext) do
    :crypto.mac(:hmac, :sha256, key, plaintext) |> binary_part(0, 12)
  end
end
