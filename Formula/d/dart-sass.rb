class DartSass < Formula
  desc "Reference implementation of Sass, written in Dart"
  homepage "https://sass-lang.com/dart-sass"
  url "https://github.com/sass/dart-sass/archive/refs/tags/1.98.0.tar.gz"
  sha256 "2eab6aebaba4e095e67b970baf8b0bdb4b934be17fdee1ca5d5da6a490b5517a"
  license "MIT"

  depends_on "buf" => :build
  depends_on "dart-sdk" => :build

  resource "language" do
    url "https://github.com/sass/sass/archive/refs/tags/embedded-protocol-3.2.0.tar.gz"
    sha256 "4e1f81684bc1666f03e52ddc790d0c2c22d99a5313fa2efe1dde4a5b5733c186"
  end

  def install
    ENV["PUB_ENVIRONMENT"] = "homebrew:sass"
    ENV["DART_SUPPRESS_ANALYTICS"] = "true"

    (buildpath/"build/language").install resource("language")

    system "dart", "pub", "get"
    with_env(UPDATE_SASS_PROTOCOL: "false") do
      system "dart", "run", "grinder", "protobuf"
    end

    args = %W[
      -Dversion=#{version}
      -Ddart-vesrion=#{Formula["dart-sdk"].version}
      -Dcompiler-version=#{version}
      -Dprotocol-version=#{resource("language").version}
    ]
    if OS.mac?
      system "dart", "compile", "exe", "--output", "sass", *args, "bin/sass.dart"
      bin.install "sass"
    else
      system "dart", "compile", "aot-snapshot", "--output", "sass.aot", *args, "bin/sass.dart"
      libexec.install "sass.aot"
      # Dart creates elf binary with inner elf binary on linux and it breaks during the bottle creation
      # So, here we copy `dartaotruntime` binary to run the compiled aot snapshot
      cp Formula["dart-sdk"].opt_libexec/"bin/dartaotruntime", libexec

      (bin/"sass").write <<~BASH
        #!/bin/bash
        exec "#{libexec}/dartaotruntime" "#{libexec}/sass.aot" "$@"
      BASH
    end
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/sass --version")

    (testpath/"test.scss").write(".class {property: 1 + 1}")
    assert_match "property: 2;", shell_output("#{bin}/sass test.scss 2>&1")

    (testpath/"input.scss").write <<~EOS
      div {
        img {
          border: 0px;
        }
      }
    EOS

    assert_equal "div img{border:0px}",
    shell_output("#{bin}/sass --style compressed input.scss").strip
  end
end
