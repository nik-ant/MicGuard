#!/bin/sh
# Writes Formula/micguard.rb for the published release that matches the version in main.swift.
# Set ARCHIVE_URL to use another archive, for example a local file:// URL for testing.
set -eu
cd "$(dirname "$0")/.."
version=$(sed -n 's/^let version = "\(.*\)"$/\1/p' Sources/MicGuard/main.swift)
[ -n "$version" ] || { echo 'Version not found' >&2; exit 1; }
url=${ARCHIVE_URL:-https://github.com/nik-ant/MicGuard/archive/refs/tags/v$version.tar.gz}
archive=$(mktemp)
trap 'rm -f "$archive"' EXIT
curl -fsSL "$url" -o "$archive"
checksum=$(shasum -a 256 "$archive" | cut -d ' ' -f 1)
mkdir -p Formula
cat > Formula/micguard.rb <<RUBY
class Micguard < Formula
  desc "Keep the system microphone off Bluetooth headsets"
  homepage "https://github.com/nik-ant/MicGuard"
  url "$url"
  version "$version"
  sha256 "$checksum"
  license "MIT"

  depends_on xcode: ["15.0", :build]
  depends_on macos: :ventura

  def install
    system "swift", "build", "-c", "release", "--disable-sandbox"
    bin.install ".build/release/micguard"
  end

  def caveats
    <<~EOS
      To choose a microphone and turn protection on, run:
        micguard
      To remove MicGuard together with its background agent and settings, run:
        micguard uninstall
    EOS
  end

  test do
    assert_equal version.to_s, shell_output("#{bin}/micguard --version").strip
  end
end
RUBY
echo "Created Formula/micguard.rb for $version"
