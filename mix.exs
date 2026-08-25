defmodule ViralDanceMediaCheck.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/johnsmith203523/viral_dance_media_check"

  def project do
    [
      app: :viral_dance_media_check,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      description: description(),
      package: package(),
      deps: deps(),
      name: "ViralDanceMediaCheck",
      source_url: @source_url,
      homepage_url: "https://viraldancemaker.com/",
      docs: [
        main: "readme",
        extras: ["README.md", "CHANGELOG.md", "LICENSE"],
        source_ref: "v#{@version}"
      ]
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp deps do
    [
      {:ex_doc, "~> 0.38", only: :dev, runtime: false}
    ]
  end

  defp description do
    "Validates image and dance-reference metadata before an authorized photo-to-dance video workflow."
  end

  defp package do
    [
      licenses: ["MIT"],
      files: ~w(lib mix.exs README.md CHANGELOG.md LICENSE),
      links: %{
        "GitHub" => @source_url,
        "AI Viral Dance Generator" => "https://viraldancemaker.com/",
        "Photo preparation guide" => "https://viraldancemaker.com/photo-to-dance-video"
      }
    ]
  end
end
