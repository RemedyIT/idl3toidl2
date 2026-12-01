# frozen_string_literal: true

require 'minitest/autorun'
require 'open3'
require 'rbconfig'

# IDL3 input that has no valid equivalent IDL must be rejected with a clear
# message instead of producing invalid IDL.
class ErrorTest < Minitest::Test
  def test_explicit_home_create_clashes_with_implicit_create
    input = File.expand_path('errors/home_create_clash.idl', __dir__)
    script = File.expand_path('../script/idl3toidl2.rb', __dir__)
    stdout, stderr, status = Open3.capture3(RbConfig.ruby, script, input)
    refute status.success?
    assert_empty stdout
    assert_match(/home H: 'create' clashes with the implicit home operation/, stderr)
  end
end
