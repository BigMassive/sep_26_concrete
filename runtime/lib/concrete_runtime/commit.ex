defmodule ConcreteRuntime.Commit do
  @moduledoc """
  Shared `ConcreteCommit` for data and information (ADR 0011).

  A tree in this slice has one branch, the blob. Data commits omit
  `read_tree` and `write_tree`. `parent_cid` is the previous commit, stored
  as a string in the JSON blob.

  Data and information share one content blob: bytes, and a `describes`
  citation that says how to interpret them (ADR 0011). The foundation's
  first commit is the one new blob with no citation. A commit written
  before the field existed stays readable. This slice still writes a
  payload map or a text string. That is storage.
  """

  def write(ipfs, opts) when is_list(opts) do
    content = Keyword.fetch!(opts, :content)
    links = Keyword.get(opts, :links, [])
    parent = Keyword.get(opts, :parent)

    with {:ok, content_tree} <- put_tree(ipfs, content),
         {:ok, links_tree} <- put_tree(ipfs, links_blob(links)),
         {:ok, read_tree} <- maybe_put_access(ipfs, Keyword.get(opts, :read)),
         {:ok, write_tree} <- maybe_put_access(ipfs, Keyword.get(opts, :write)) do
      commit =
        %{
          "type" => "ConcreteCommit",
          "content_tree" => content_tree,
          "links_tree" => links_tree,
          "parent_cid" => parent
        }
        |> put_tree_field("read_tree", read_tree)
        |> put_tree_field("write_tree", write_tree)

      ipfs.add_json(commit)
    end
  end

  def advance(ipfs, head_cid, opts) when is_binary(head_cid) and is_list(opts) do
    with {:ok, prev} <- ipfs.cat_json(head_cid),
         {:ok, content_tree} <-
           keep_or_replace(ipfs, prev["content_tree"], Keyword.get(opts, :content)),
         {:ok, links_tree} <-
           keep_or_replace(ipfs, prev["links_tree"], links_or_nil(Keyword.get(opts, :links))),
         {:ok, read_tree} <- keep_or_access(ipfs, prev["read_tree"], Keyword.get(opts, :read)),
         {:ok, write_tree} <- keep_or_access(ipfs, prev["write_tree"], Keyword.get(opts, :write)) do
      commit =
        %{
          "type" => "ConcreteCommit",
          "content_tree" => content_tree,
          "links_tree" => links_tree,
          "parent_cid" => head_cid
        }
        |> put_tree_field("read_tree", read_tree)
        |> put_tree_field("write_tree", write_tree)

      ipfs.add_json(commit)
    end
  end

  def load(ipfs, head_cid) when is_binary(head_cid) do
    with {:ok, commit} <- ipfs.cat_json(head_cid),
         {:ok, content} <- cat_branch(ipfs, commit["content_tree"]),
         {:ok, links_blob} <- cat_branch(ipfs, commit["links_tree"]),
         {:ok, read} <- maybe_cat_access(ipfs, commit["read_tree"]),
         {:ok, write} <- maybe_cat_access(ipfs, commit["write_tree"]) do
      {:ok,
       %{
         parent_cid: commit["parent_cid"],
         content: content,
         links: decode_links(links_blob["entries"] || []),
         read: read,
         write: write
       }}
    end
  end

  @doc """
  Parent steps from the live head back to `pinned`. Zero means the pin is the
  live head. Four or more steps, and a pin the walk does not reach, are
  reported as 4, the darkest discovery shade.
  """
  def distance(ipfs, head_cid, pinned) when is_binary(head_cid) and is_binary(pinned) do
    walk_distance(ipfs, head_cid, pinned, 0)
  end

  def distance(_ipfs, _head, _pinned), do: {:ok, 4}

  def data_content(payload, opts \\ []) when is_map(payload) and is_list(opts) do
    %{"type" => "ConcreteContentBlob", "kind" => "data", "payload" => payload}
    |> put_describes(Keyword.get(opts, :describes))
  end

  def info_content(text, opts \\ []) when is_binary(text) and is_list(opts) do
    %{"type" => "ConcreteContentBlob", "kind" => "info", "text" => text}
    |> put_describes(Keyword.get(opts, :describes))
  end

  @doc """
  The `{DID, commit CID}` pair a content blob or a foundation triple cites.
  """
  def citation(%{"did" => did, "cid" => cid}) when is_binary(did) and is_binary(cid),
    do: citation(did, cid)

  def citation(%{did: did, cid: cid}) when is_binary(did) and is_binary(cid),
    do: citation(did, cid)

  def citation(did, cid) when is_binary(did) and is_binary(cid) and did != "" and cid != "",
    do: %{"did" => did, "cid" => cid}

  @doc """
  The citation beside `kind`, or nil when the blob does not carry one.
  """
  def describes(%{"describes" => value}), do: describes_value(value)
  def describes(_), do: nil

  def title_from_text(text) when is_binary(text) do
    text
    |> String.split(~r/\R/u, parts: 2)
    |> List.first()
    |> to_string()
    |> String.trim()
    |> String.slice(0, 48)
  end

  def title_from_text(_), do: ""

  def project_links(entries, self) when is_list(entries) do
    entries
    |> Enum.flat_map(fn entry ->
      ends =
        Enum.map(entry.ends, fn ending ->
          %{did: ending.did, cid: ending.cid}
        end)

      wendy =
        if entry.wendy in [nil, self] do
          []
        else
          [%{did: entry.wendy, cid: nil}]
        end

      ends ++ wendy
    end)
    |> Enum.reject(&(&1.did in [nil, "", self]))
    |> Enum.uniq_by(& &1.did)
  end

  defp walk_distance(_ipfs, head, pinned, steps) when head == pinned, do: {:ok, steps}

  defp walk_distance(_ipfs, _head, _pinned, steps) when steps >= 4, do: {:ok, 4}

  defp walk_distance(ipfs, head, pinned, steps) do
    case ipfs.cat_json(head) do
      {:ok, %{"parent_cid" => parent}} when is_binary(parent) and parent != "" ->
        walk_distance(ipfs, parent, pinned, steps + 1)

      _ ->
        {:ok, 4}
    end
  end

  defp keep_or_replace(_ipfs, existing, nil), do: {:ok, existing}

  defp keep_or_replace(ipfs, _existing, blob) when is_map(blob), do: put_tree(ipfs, blob)

  defp keep_or_access(_ipfs, existing, nil), do: {:ok, existing}

  defp keep_or_access(ipfs, _existing, entries) when is_list(entries),
    do: maybe_put_access(ipfs, entries)

  defp links_or_nil(nil), do: nil
  defp links_or_nil(entries) when is_list(entries), do: links_blob(entries)

  defp put_tree(ipfs, blob) when is_map(blob) do
    with {:ok, cid} <- ipfs.add_json(blob) do
      ipfs.add_json(%{"type" => "ConcreteGitTree", "branches" => [cid]})
    end
  end

  defp maybe_put_access(_ipfs, nil), do: {:ok, nil}

  defp maybe_put_access(ipfs, entries) when is_list(entries) do
    put_tree(ipfs, %{
      "type" => "ConcreteAccessBlob",
      "entries" => ConcreteRuntime.AccessEntries.dump(entries)
    })
  end

  defp put_tree_field(commit, _key, nil), do: commit
  defp put_tree_field(commit, key, cid), do: Map.put(commit, key, cid)

  defp put_describes(blob, nil), do: blob
  defp put_describes(blob, value), do: Map.put(blob, "describes", citation(value))

  defp describes_value(%{"did" => did, "cid" => cid})
       when is_binary(did) and is_binary(cid) and did != "" and cid != "" do
    %{"did" => did, "cid" => cid}
  end

  defp describes_value(_), do: nil

  defp links_blob(entries) do
    %{
      "type" => "ConcreteLinksBlob",
      "entries" =>
        Enum.map(entries, fn entry ->
          %{
            "wendy" => entry.wendy,
            "ends" =>
              Enum.map(entry.ends, fn ending ->
                %{"did" => ending.did, "cid" => ending.cid}
              end)
          }
        end)
    }
  end

  defp cat_branch(ipfs, tree_cid) when is_binary(tree_cid) do
    with {:ok, %{"branches" => [blob | _]}} <- ipfs.cat_json(tree_cid) do
      ipfs.cat_json(blob)
    end
  end

  defp cat_branch(_ipfs, _), do: {:error, :missing_tree}

  defp maybe_cat_access(_ipfs, nil), do: {:ok, nil}
  defp maybe_cat_access(_ipfs, ""), do: {:ok, nil}

  defp maybe_cat_access(ipfs, tree_cid) do
    with {:ok, blob} <- cat_branch(ipfs, tree_cid) do
      {:ok, ConcreteRuntime.AccessEntries.load(blob["entries"] || [])}
    end
  end

  defp decode_links(entries) do
    Enum.map(entries, fn entry ->
      %{
        wendy: entry["wendy"],
        ends:
          Enum.map(entry["ends"] || [], fn ending ->
            %{did: ending["did"], cid: ending["cid"]}
          end)
      }
    end)
  end
end
