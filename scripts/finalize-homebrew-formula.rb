#!/usr/bin/env ruby
# frozen_string_literal: true

formula_path = ARGV.fetch(0, "Formula/things-ai.rb")
expected_version = ARGV[1]
content = File.read(formula_path)

unless content.match?(/^class ThingsAi < Formula$/)
  abort "#{formula_path}: expected `class ThingsAi < Formula`"
end

if content.match?(/^  test do$/)
  abort "#{formula_path}: Formula already has a test block"
end

# Homebrew can infer the stable version from the release URL. Keeping an
# explicit version makes `brew audit --strict` fail for cargo-dist formulas.
content = content.sub(/^  version "[^"]+"\n/, "")

unless content.match?(/^  test do$/)
  test_block = <<~'RUBY'

      test do
        assert_match version.to_s, shell_output("#{bin}/ta --version")
      end
    end
  RUBY
  content = content.sub(/^end\s*\z/, test_block)
end

unless content.match?(/^  test do$/)
  abort "#{formula_path}: failed to add test block"
end

# cargo-dist emits a BINARY_ALIASES table plus two single-use helpers. When
# every alias map is empty (the current release config) the helpers are dead
# code, and `brew style` / `brew audit --strict` reject them as
# Homebrew/SingleUseMethod. Drop them so the generated formula validates; if a
# future release actually configures aliases this block is skipped and the
# formula is left untouched.
aliases = content[/^  BINARY_ALIASES = \{\n((?:    "[^"]+": \{\},?\n)+)  \}\n\n/, 1]
if aliases && aliases.lines.all? { |line| line.match?(/"[^"]+": \{\},?$/) }
  content = content
    .sub(/^  BINARY_ALIASES = \{\n(?:    "[^"]+": \{\},?\n)+  \}\n\n/, "")
    .sub(/^  def target_triple\n.*?^  end\n\n/m, "")
    .sub(/^  def install_binary_aliases!\n.*?^  end\n\n/m, "")
    .sub(/^    install_binary_aliases!\n\n/, "")
end

if expected_version && !content.include?("/download/v#{expected_version}/")
  abort "#{formula_path}: release URLs do not match version #{expected_version}"
end

File.write(formula_path, content)
