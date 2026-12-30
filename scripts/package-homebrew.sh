#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p dist Formula
COPYFILE_DISABLE=1 tar -czf dist/micguard-0.1.0.tar.gz Package.swift Sources Tests assets
archive="$(pwd)/dist/micguard-0.1.0.tar.gz"
checksum=$(shasum -a 256 "$archive" | cut -d ' ' -f 1)
cat > Formula/micguard.rb <<RUBY
class Micguard < Formula
  desc "Keep the macOS system microphone off Bluetooth headsets"
  homepage "https://github.com/WantbeFree/MicLock"
  url "file://$archive"
  version "0.1.0"
  sha256 "$checksum"
  depends_on :macos
  depends_on macos: :ventura
  depends_on xcode: ["15.0", :build]

  def install
    system "swift", "build", "-c", "release", "--disable-sandbox"
    bin.install ".build/release/micguard"
  end

  test do
    assert_equal "0.1.0", shell_output("#{bin}/micguard --version").strip
  end
end
RUBY
printf 'Created %s and Formula/micguard.rb\n' "$archive"
