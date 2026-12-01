# frozen_string_literal: true

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

# Converts every IDL file under test/fixtures and compares the generated IDL2
# with the file of the same relative path under test/golden.
class GoldenIdl2Test < Minitest::Test
  def test_every_idl_fixture_matches_its_golden_file
    fixtures_dir = File.expand_path('fixtures', __dir__)
    golden_dir = File.expand_path('golden', __dir__)
    fixtures = Dir[File.join(fixtures_dir, '**', '*.idl')].sort
    refute_empty fixtures, 'no IDL fixtures found'

    missing_goldens = []
    fixtures.each do |input|
      relative_path = input.delete_prefix(fixtures_dir + File::SEPARATOR)
      expected = File.join(golden_dir, relative_path)
      generated = generate(input)
      unless File.file?(expected)
        missing_goldens << expected
        warn "Missing golden file: #{expected}\nGenerated IDL2:\n#{generated}"
        next
      end

      assert_equal File.read(expected), generated, relative_path
    end

    assert_empty missing_goldens, "missing golden files: #{missing_goldens.join(', ')}"
  end

  private

  def generate(input)
    script = File.expand_path('../script/idl3toidl2.rb', __dir__)
    stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, input)
    assert status.success?, "generator failed for #{input}: #{stderr}"
    stdout
  end
end
