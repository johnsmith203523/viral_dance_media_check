defmodule ViralDanceMediaCheckTest do
  use ExUnit.Case, async: true
  doctest ViralDanceMediaCheck

  @valid_image %{
    format: "png",
    size_bytes: 2_400_000,
    width: 1080,
    height: 1920,
    framing: "full_body",
    subject_count: 1,
    authorized: true
  }

  @valid_reference %{
    format: "mp4",
    duration_seconds: 12,
    width: 1080,
    height: 1920,
    motion_scope: "full_body",
    subject_count: 1,
    authorized: true
  }

  test "accepts supported image metadata" do
    assert {:ok, %{aspect_ratio: "9:16", recommended_motion: :full_body}} =
             ViralDanceMediaCheck.validate_image(@valid_image)
  end

  test "accepts string keys and a dotted extension" do
    image = Map.new(@valid_image, fn {key, value} -> {Atom.to_string(key), value} end)
    image = Map.put(image, "format", ".WEBP")
    assert {:ok, %{valid: true}} = ViralDanceMediaCheck.validate_image(image)
  end

  test "returns all detectable image errors" do
    assert {:error, errors} =
             ViralDanceMediaCheck.validate_image(%{
               format: "gif",
               size_bytes: 10_000_001,
               width: 0,
               height: "1920",
               framing: "portrait",
               subject_count: 2,
               authorized: false
             })

    assert {:format, :unsupported_format} in errors
    assert {:size_bytes, :exceeds_maximum} in errors
    assert {:width, :must_be_a_positive_integer} in errors
    assert {:height, :must_be_a_positive_integer} in errors
    assert {:framing, :unsupported_value} in errors
    assert {:subject_count, :must_equal_one} in errors
    assert {:authorized, :must_be_confirmed} in errors
  end

  test "accepts a supported dance reference" do
    assert {:ok, %{duration_seconds: 12, motion_scope: :full_body}} =
             ViralDanceMediaCheck.validate_reference(@valid_reference)
  end

  test "rejects an unsupported duration" do
    reference = Map.put(@valid_reference, :duration_seconds, 21)
    assert {:error, errors} = ViralDanceMediaCheck.validate_reference(reference)
    assert {:duration_seconds, :outside_supported_range} in errors
  end

  test "rejects a full-body reference paired with a half-body image" do
    image = Map.put(@valid_image, :framing, "half_body")

    assert {:error, [pair: :full_body_motion_requires_full_body_or_character_image]} =
             ViralDanceMediaCheck.validate_pair(image, @valid_reference)
  end

  test "reports vertical readiness for a compatible pair" do
    assert {:ok, %{vertical_ready: true}} =
             ViralDanceMediaCheck.validate_pair(@valid_image, @valid_reference)
  end

  test "rejects non-map input" do
    assert {:error, [metadata: :must_be_a_map]} = ViralDanceMediaCheck.validate_image(nil)
  end
end
