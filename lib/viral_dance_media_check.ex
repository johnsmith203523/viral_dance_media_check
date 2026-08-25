defmodule ViralDanceMediaCheck do
  @moduledoc """
  Validates user-supplied metadata for source images and dance-reference videos.

  The library performs deterministic preflight checks only. It does not inspect
  media bytes, detect people, upload files, or call an AI service. Applications
  remain responsible for collecting accurate metadata and obtaining permission
  to use every source asset.
  """

  @image_formats ~w(jpg jpeg png webp)
  @reference_formats ~w(mp4 mov)
  @framings ~w(full_body half_body upper_body character)
  @motion_scopes ~w(full_body upper_body)
  @max_image_bytes 10_000_000
  @min_duration 3
  @max_duration 20

  @type validation_error :: {atom(), atom()}
  @type result :: {:ok, map()} | {:error, [validation_error()]}

  @doc """
  Validates metadata for a source image.

  Required fields are `format`, `size_bytes`, `width`, `height`, `framing`,
  `subject_count`, and `authorized`. Both atom and string keys are accepted.

  ## Example

      iex> ViralDanceMediaCheck.validate_image(%{
      ...>   format: "png", size_bytes: 2_400_000, width: 1080, height: 1920,
      ...>   framing: "full_body", subject_count: 1, authorized: true
      ...> })
      {:ok, %{aspect_ratio: "9:16", media_type: :image, recommended_motion: :full_body, valid: true}}

  """
  @spec validate_image(map()) :: result()
  def validate_image(metadata) when is_map(metadata) do
    errors =
      []
      |> check_format(metadata, :format, @image_formats)
      |> check_positive_integer(metadata, :size_bytes)
      |> check_maximum(metadata, :size_bytes, @max_image_bytes)
      |> check_positive_integer(metadata, :width)
      |> check_positive_integer(metadata, :height)
      |> check_member(metadata, :framing, @framings)
      |> check_single_subject(metadata)
      |> check_authorized(metadata)

    case errors do
      [] ->
        {:ok,
         %{
           valid: true,
           media_type: :image,
           aspect_ratio: aspect_ratio(value(metadata, :width), value(metadata, :height)),
           recommended_motion: recommended_motion(value(metadata, :framing))
         }}

      _ ->
        {:error, Enum.reverse(errors)}
    end
  end

  def validate_image(_), do: {:error, [metadata: :must_be_a_map]}

  @doc """
  Validates metadata for a dance-reference video.

  Reference videos must be MP4 or MOV, last from 3 through 20 seconds, contain
  one primary subject, and include an explicit authorization confirmation.
  """
  @spec validate_reference(map()) :: result()
  def validate_reference(metadata) when is_map(metadata) do
    errors =
      []
      |> check_format(metadata, :format, @reference_formats)
      |> check_number(metadata, :duration_seconds)
      |> check_range(metadata, :duration_seconds, @min_duration, @max_duration)
      |> check_positive_integer(metadata, :width)
      |> check_positive_integer(metadata, :height)
      |> check_member(metadata, :motion_scope, @motion_scopes)
      |> check_single_subject(metadata)
      |> check_authorized(metadata)

    case errors do
      [] ->
        {:ok,
         %{
           valid: true,
           media_type: :dance_reference,
           aspect_ratio: aspect_ratio(value(metadata, :width), value(metadata, :height)),
           duration_seconds: value(metadata, :duration_seconds),
           motion_scope: normalize(value(metadata, :motion_scope)) |> String.to_atom()
         }}

      _ ->
        {:error, Enum.reverse(errors)}
    end
  end

  def validate_reference(_), do: {:error, [metadata: :must_be_a_map]}

  @doc """
  Validates an image and dance reference together.

  In addition to validating each item, this check rejects a full-body dance
  reference when the source image only contains half-body or upper-body framing.
  """
  @spec validate_pair(map(), map()) :: result()
  def validate_pair(image, reference) do
    with {:ok, image_report} <- validate_image(image),
         {:ok, reference_report} <- validate_reference(reference),
         :ok <- compatible_framing(image, reference) do
      {:ok,
       %{
         valid: true,
         image: image_report,
         reference: reference_report,
         vertical_ready:
           vertical?(image_report.aspect_ratio) and vertical?(reference_report.aspect_ratio)
       }}
    end
  end

  @doc "Returns a reduced aspect ratio such as `9:16`."
  @spec aspect_ratio(pos_integer(), pos_integer()) :: String.t()
  def aspect_ratio(width, height)
      when is_integer(width) and width > 0 and is_integer(height) and height > 0 do
    divisor = Integer.gcd(width, height)
    "#{div(width, divisor)}:#{div(height, divisor)}"
  end

  def aspect_ratio(_, _), do: "unknown"

  defp compatible_framing(image, reference) do
    framing = normalize(value(image, :framing))
    motion_scope = normalize(value(reference, :motion_scope))

    if framing in ["half_body", "upper_body"] and motion_scope == "full_body" do
      {:error, [pair: :full_body_motion_requires_full_body_or_character_image]}
    else
      :ok
    end
  end

  defp recommended_motion(framing) when framing in ["full_body", :full_body], do: :full_body
  defp recommended_motion(framing) when framing in ["character", :character], do: :full_body
  defp recommended_motion(_), do: :upper_body

  defp vertical?(ratio) do
    case String.split(ratio, ":") do
      [width, height] -> String.to_integer(width) < String.to_integer(height)
      _ -> false
    end
  end

  defp check_format(errors, metadata, field, supported) do
    format = normalize(value(metadata, field))
    if format in supported, do: errors, else: [{field, :unsupported_format} | errors]
  end

  defp check_positive_integer(errors, metadata, field) do
    case value(metadata, field) do
      number when is_integer(number) and number > 0 -> errors
      _ -> [{field, :must_be_a_positive_integer} | errors]
    end
  end

  defp check_number(errors, metadata, field) do
    case value(metadata, field) do
      number when is_number(number) and number > 0 -> errors
      _ -> [{field, :must_be_a_positive_number} | errors]
    end
  end

  defp check_maximum(errors, metadata, field, maximum) do
    case value(metadata, field) do
      number when is_integer(number) and number > maximum -> [{field, :exceeds_maximum} | errors]
      _ -> errors
    end
  end

  defp check_range(errors, metadata, field, minimum, maximum) do
    case value(metadata, field) do
      number when is_number(number) and (number < minimum or number > maximum) ->
        [{field, :outside_supported_range} | errors]

      _ ->
        errors
    end
  end

  defp check_member(errors, metadata, field, allowed) do
    if normalize(value(metadata, field)) in allowed,
      do: errors,
      else: [{field, :unsupported_value} | errors]
  end

  defp check_single_subject(errors, metadata) do
    if value(metadata, :subject_count) == 1,
      do: errors,
      else: [{:subject_count, :must_equal_one} | errors]
  end

  defp check_authorized(errors, metadata) do
    if value(metadata, :authorized) == true,
      do: errors,
      else: [{:authorized, :must_be_confirmed} | errors]
  end

  defp value(metadata, key), do: Map.get(metadata, key, Map.get(metadata, Atom.to_string(key)))
  defp normalize(value) when is_atom(value), do: Atom.to_string(value) |> String.downcase()

  defp normalize(value) when is_binary(value),
    do: value |> String.trim() |> String.downcase() |> String.trim_leading(".")

  defp normalize(_), do: ""
end
