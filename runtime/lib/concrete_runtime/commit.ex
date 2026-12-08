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
  Content blob whose bytes are a prolly root. `describes` stays on this blob.
  `key_name` names the K_DAG. The key itself is not stored.
  """
  def prolly_content(%{root: root} = spec, opts \\ []) when is_binary(root) and is_list(opts) do
    %{
      "type" => "ConcreteContentBlob",
      "kind" => "prolly",
      "root" => root,
      "sealed" => Map.get(spec, :sealed, false),
      "key_name" => Map.get(spec, :key_name)
    }
    |> put_describes(Keyword.get(opts, :describes))
  end

  def dump_entry(%{wendy: wendy, ends: ends}) do
    %{"wendy" => wendy, "ends" => Enum.map(ends, &dump_ending/1)}
  end

  def load_entry(%{"wendy" => wendy} = entry) do
    %{wendy: wendy, ends: Enum.map(entry["ends"] || [], &load_ending/1)}
  end

  def load_entry(_), do: nil

  def dump_ending(%{did: did, cid: cid} = ending) do
    case point_dump(Map.get(ending, :point)) do
      nil -> %{"did" => did, "cid" => cid}
      point -> %{"did" => did, "cid" => cid, "point" => point}
    end
  end

  def load_ending(%{"did" => did, "cid" => cid} = ending) do
    base = %{did: did, cid: cid}

    case point_load(ending["point"]) do
      nil -> base
      point -> Map.put(base, :point, point)
    end
  end

  def load_ending(_), do: nil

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
    %{"type" => "ConcreteLinksBlob", "entries" => Enum.map(entries, &dump_entry/1)}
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
    entries
    |> Enum.map(&load_entry/1)
    |> Enum.reject(&is_nil/1)
  end

  defp point_dump(nil), do: nil

  defp point_dump(point) when is_map(point) do
    dumped =
      %{}
      |> put_point_bin("part_id", point_field(point, :part_id))
      |> put_point_bin("chunk", point_field(point, :chunk))
      |> put_point_bin("path", point_field(point, :path))
      |> put_point_position(point_field(point, :position), point_field(point, :chunk))

    if dumped == %{}, do: nil, else: dumped
  end

  defp point_dump(_), do: nil

  defp point_load(nil), do: nil

  defp point_load(point) when is_map(point) do
    loaded =
      %{}
      |> put_point_atom(:part_id, point["part_id"])
      |> put_point_atom(:chunk, point["chunk"])
      |> put_point_atom(:path, point["path"])
      |> put_point_atom_position(point["position"], point["chunk"])

    if loaded == %{}, do: nil, else: loaded
  end

  defp point_load(_), do: nil

  defp point_field(point, key), do: Map.get(point, key) || Map.get(point, Atom.to_string(key))

  defp put_point_bin(map, _key, value) when not is_binary(value) or value == "", do: map
  defp put_point_bin(map, key, value), do: Map.put(map, key, value)

  defp put_point_position(map, position, chunk)
       when is_integer(position) and position >= 0 and is_binary(chunk) and chunk != "",
       do: Map.put(map, "position", position)

  defp put_point_position(map, _, _), do: map

  defp put_point_atom(map, _key, value) when not is_binary(value) or value == "", do: map
  defp put_point_atom(map, key, value), do: Map.put(map, key, value)

  defp put_point_atom_position(map, position, chunk)
       when is_integer(position) and position >= 0 and is_binary(chunk) and chunk != "",
       do: Map.put(map, :position, position)

  defp put_point_atom_position(map, _, _), do: map
end
